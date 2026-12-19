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
import 'package:archive/archive_io.dart';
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

/// Exports every page of the current workspace as Markdown files in a zip
/// (one folder per space) and opens the share sheet.
Future<bool> zExportWorkspace({
  required String workspaceId,
  required String workspaceName,
  required fixnum.Int64 userId,
}) async {
  try {
    final service = WorkspaceService(workspaceId: workspaceId, userId: userId);
    final roots = [
      ...await service.getPublicViews().fold((s) => s, (_) => <ViewPB>[]),
      ...await service.getPrivateViews().fold((s) => s, (_) => <ViewPB>[]),
    ];
    final dir = await _exportDir();
    final root = Directory(p.join(dir.path, _safeName(workspaceName)));
    root.createSync(recursive: true);

    Future<void> write(ViewPB view, String folder, int depth) async {
      if (depth > 12) return;
      final name = _safeName(zPageName(view));
      if (view.layout == ViewLayoutPB.Document && !view.isSpace) {
        final document = await zLoadDocument(view.id);
        if (document != null) {
          var file = File(p.join(folder, '$name.md'));
          var i = 2;
          while (file.existsSync()) {
            file = File(p.join(folder, '$name ($i).md'));
            i++;
          }
          await file.writeAsString(await customDocumentToMarkdown(document));
        }
      }
      final children = await ViewBackendService.getChildViews(viewId: view.id)
          .fold((s) => s, (_) => <ViewPB>[]);
      if (children.isNotEmpty) {
        final sub = Directory(p.join(folder, name));
        sub.createSync(recursive: true);
        for (final child in children) {
          await write(child, sub.path, depth + 1);
        }
      }
    }

    for (final view in roots) {
      await write(view, root.path, 0);
    }

    final zipPath = p.join(dir.path, '${_safeName(workspaceName)}.zip');
    final encoder = ZipFileEncoder()..create(zipPath);
    await encoder.addDirectory(root);
    await encoder.close();
    await Share.shareXFiles([XFile(zipPath, mimeType: 'application/zip')]);
    return true;
  } catch (e) {
    Log.error('zenda export workspace failed: $e');
    return false;
  }
}
