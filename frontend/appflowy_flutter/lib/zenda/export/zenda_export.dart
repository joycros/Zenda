import 'dart:convert';
import 'dart:io';

import 'package:appflowy/plugins/document/application/document_data_pb_extension.dart';
import 'package:appflowy/plugins/document/application/document_service.dart';
import 'package:appflowy/shared/markdown_to_document.dart';
import 'package:appflowy/workspace/application/view/view_ext.dart';
import 'package:appflowy/workspace/application/view/view_service.dart';
import 'package:appflowy/workspace/application/workspace/workspace_service.dart';
import 'package:appflowy/zenda/zenda_utils.dart';
import 'package:appflowy_result/appflowy_result.dart';
import 'package:appflowy_backend/log.dart';
import 'package:appflowy_backend/protobuf/flowy-folder/view.pb.dart';
import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:archive/archive.dart';
import 'package:fixnum/fixnum.dart' as fixnum;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Counts the words of a document.
int zWordCount(Document document) {
  final pattern = RegExp(r'[^\s]+');
  var count = 0;
  void visit(Node node) {
    final delta = node.delta;
    if (delta != null) {
      count += pattern.allMatches(delta.toPlainText()).length;
    }
    for (final child in node.children) {
      visit(child);
    }
  }

  visit(document.root);
  return count;
}

Future<Document?> zLoadDocument(String viewId) async {
  final result = await DocumentService().openDocument(documentId: viewId);
  return result.fold((s) => s.toDocument(), (_) => null);
}

Future<int?> zWordCountOf(String viewId) async {
  final document = await zLoadDocument(viewId);
  return document == null ? null : zWordCount(document);
}

String _safeName(String name) {
  final cleaned = name.replaceAll(RegExp(r'[\\/:*?"<>|\n\r\t]'), ' ').trim();
  if (cleaned.isEmpty) return zt('page.untitled');
  return cleaned.length > 80 ? cleaned.substring(0, 80) : cleaned;
}

Future<Directory> _exportDir() async {
  final temp = await getTemporaryDirectory();
  final dir = Directory(p.join(temp.path, 'zenda_export'));
  if (dir.existsSync()) {
    dir.deleteSync(recursive: true);
  }
  dir.createSync(recursive: true);
  return dir;
}

/// Exports one page as a Markdown file and opens the share sheet.
/// Returns false when the page could not be exported.
Future<bool> zExportPage(ViewPB view) async {
  try {
    final document = await zLoadDocument(view.id);
    if (document == null) return false;
    final markdown = await customDocumentToMarkdown(document);
    final dir = await _exportDir();
    final file = File(p.join(dir.path, '${_safeName(zPageName(view))}.md'));
    await file.writeAsString(markdown);
    await Share.shareXFiles([XFile(file.path, mimeType: 'text/markdown')]);
    return true;
  } catch (e) {
    Log.error('zenda export page failed: $e');
    return false;
  }
}

/// Markdown of one page plus its images (paths inside the page's folder).
Future<(String, List<ArchiveFile>)> _pageMarkdown(Document document) async {
  final images = <ArchiveFile>[];
  try {
    final markdown = await customDocumentToMarkdown(
      document,
      // only used to name the archive; nothing is written or shared
      path: 'page.md',
      onArchive: (archive) async {
        for (final file in archive.files) {
          if (file.isFile && !file.name.endsWith('.md')) {
            images.add(file);
          }
        }
      },
    );
    return (markdown, images);
  } catch (e) {
    // e.g. an image that can't be read: keep the text without images
    Log.warn('zenda export: page with images failed, text only: $e');
    return (documentToMarkdown(document), <ArchiveFile>[]);
  }
}

/// Builds a zip with every page of the workspace as Markdown files (one
/// folder per space, images next to their page). Returns null when nothing
/// could be exported.
Future<File?> zBuildWorkspaceZip({
  required String workspaceId,
  required String workspaceName,
  required fixnum.Int64 userId,
}) async {
  final service = WorkspaceService(workspaceId: workspaceId, userId: userId);
  final roots = [
    ...await service.getPublicViews().fold((s) => s, (e) {
      Log.error('zenda export: public views failed: $e');
      return <ViewPB>[];
    }),
    ...await service.getPrivateViews().fold((s) => s, (e) {
      Log.warn('zenda export: private views failed: $e');
      return <ViewPB>[];
    }),
  ];

  final archive = Archive();
  final usedNames = <String>{};
  var pages = 0;
  var failed = 0;

  String unique(String path) {
    var candidate = path;
    var i = 2;
    while (usedNames.contains(candidate.toLowerCase())) {
      final ext = p.extension(path);
      candidate = '${p.withoutExtension(path)} ($i)$ext';
      i++;
    }
    usedNames.add(candidate.toLowerCase());
    return candidate;
  }

  void addFile(String path, List<int> bytes) {
    archive.addFile(ArchiveFile(path, bytes.length, bytes));
  }

  Future<void> write(ViewPB view, String folder, int depth) async {
    if (depth > 12) return;
    final name = _safeName(zPageName(view));
    if (view.layout == ViewLayoutPB.Document && !view.isSpace) {
      try {
        final document = await zLoadDocument(view.id);
        if (document == null) {
          failed++;
        } else {
          final (markdown, images) = await _pageMarkdown(document);
          final mdPath = unique(p.posix.join(folder, '$name.md'));
          addFile(mdPath, utf8.encode(markdown));
          for (final image in images) {
            final bytes = image.content as List<int>;
            addFile(p.posix.join(folder, image.name), bytes);
          }
          pages++;
        }
      } catch (e) {
        failed++;
        Log.error('zenda export: page "$name" failed: $e');
      }
    }
    final children = await ViewBackendService.getChildViews(viewId: view.id)
        .fold((s) => s, (_) => <ViewPB>[]);
    if (children.isNotEmpty) {
      final sub = unique(p.posix.join(folder, name));
      for (final child in children) {
        await write(child, sub, depth + 1);
      }
    }
  }

  final rootFolder = _safeName(workspaceName);
  for (final view in roots) {
    await write(view, rootFolder, 0);
  }
  Log.info('zenda export: $pages pages, $failed failed');
  if (pages == 0) {
    return null;
  }

  final bytes = ZipEncoder().encode(archive);
  if (bytes == null || bytes.isEmpty) {
    return null;
  }
  final dir = await _exportDir();
  final file = File(p.join(dir.path, '$rootFolder.zip'));
  await file.writeAsBytes(bytes, flush: true);
  return file;
}

/// Exports every page of the current workspace as Markdown files in a zip
/// (one folder per space) and opens the share sheet.
Future<bool> zExportWorkspace({
  required String workspaceId,
  required String workspaceName,
  required fixnum.Int64 userId,
}) async {
  try {
    final file = await zBuildWorkspaceZip(
      workspaceId: workspaceId,
      workspaceName: workspaceName,
      userId: userId,
    );
    if (file == null) {
      return false;
    }
    await Share.shareXFiles([
      XFile(file.path, mimeType: 'application/zip'),
    ]);
    return true;
  } catch (e, s) {
    Log.error('zenda export workspace failed: $e\n$s');
    return false;
  }
}
