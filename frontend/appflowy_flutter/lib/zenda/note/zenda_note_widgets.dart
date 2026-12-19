import 'dart:async';

import 'package:appflowy/zenda/export/zenda_export.dart';
import 'package:appflowy/zenda/zenda_style.dart';
import 'package:appflowy/zenda/zenda_utils.dart';
import 'package:appflowy_backend/protobuf/flowy-folder/view.pb.dart';
import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:flutter/material.dart';

/// Editor of the note that is open on screen (for undo / redo in the bar).
final ValueNotifier<EditorState?> zendaActiveEditor = ValueNotifier(null);

/// "Düzenlendi 09:05 · 214 kelime" under the note title.
class ZNoteMeta extends StatefulWidget {
  const ZNoteMeta({super.key, required this.editorState, required this.view});

  final EditorState editorState;
  final ViewPB view;

  @override
  State<ZNoteMeta> createState() => _ZNoteMetaState();
}

class _ZNoteMetaState extends State<ZNoteMeta> {
  StreamSubscription? _subscription;
  Timer? _timer;
  late DateTime _edited = widget.view.lastEdited > 0
      ? zTime(widget.view.lastEdited)
      : zTime(widget.view.createTime);
  late int _words = zWordCount(widget.editorState.document);

  @override
  void initState() {
    super.initState();
    _subscription = widget.editorState.transactionStream.listen((value) {
      final (time, transaction, _) = value;
      if (time != TransactionTime.after || transaction.operations.isEmpty) {
        return;
      }
      _timer?.cancel();
      _timer = Timer(const Duration(milliseconds: 400), () {
        if (!mounted) return;
        setState(() {
          _edited = DateTime.now();
          _words = zWordCount(widget.editorState.document);
        });
      });
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        zt(
          _words == 1 ? 'note.metaOne' : 'note.meta',
          args: [zHourMinute(context, _edited), '$_words'],
        ),
        key: const ValueKey('zenda_note_meta'),
        style: zText(13.5, color: ZColors.textSecondary),
      ),
    );
  }
}

/// Round undo and redo buttons; dimmed when there is nothing to undo/redo.
class ZUndoRedoButtons extends StatefulWidget {
  const ZUndoRedoButtons({super.key});

  @override
  State<ZUndoRedoButtons> createState() => _ZUndoRedoButtonsState();
}

class _ZUndoRedoButtonsState extends State<ZUndoRedoButtons> {
  EditorState? _editor;
  StreamSubscription? _subscription;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    zendaActiveEditor.addListener(_attach);
    _attach();
  }

  void _attach() {
    final editor = zendaActiveEditor.value;
    if (editor == _editor) return;
    _subscription?.cancel();
    _editor = editor;
    _subscription = editor?.transactionStream.listen((_) {
      _refresh();
      // the undo manager can add its entry a moment later
      _timer?.cancel();
      _timer = Timer(const Duration(milliseconds: 700), _refresh);
    });
    _refresh();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    zendaActiveEditor.removeListener(_attach);
    _subscription?.cancel();
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    final editor = _editor;
    final canUndo = editor != null &&
        editor.editable &&
        editor.undoManager.undoStack.isNonEmpty;
    final canRedo = editor != null &&
        editor.editable &&
        editor.undoManager.redoStack.isNonEmpty;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ZRoundButton(
          key: const ValueKey('zenda_note_undo'),
          icon: ZIcons.undo2,
          enabled: canUndo,
          tooltip: zt('note.undo'),
          onTap: () {
            editor?.undoManager.undo();
            _refresh();
          },
        ),
        const SizedBox(width: 8),
        ZRoundButton(
          key: const ValueKey('zenda_note_redo'),
          icon: ZIcons.redo2,
          enabled: canRedo,
          tooltip: zt('note.redo'),
          onTap: () {
            editor?.undoManager.redo();
            _refresh();
          },
        ),
      ],
    );
  }
}

/// Note screen top bar (not-ekrani-taslak): back, space name, palette,
/// undo, redo, "…".
class ZendaNoteAppBar extends StatelessWidget implements PreferredSizeWidget {
  const ZendaNoteAppBar({
    super.key,
    required this.spaceName,
    required this.onBack,
    this.onPalette,
    this.onMore,
    this.showUndoRedo = true,
  });

  final Future<String> spaceName;
  final VoidCallback onBack;
  final VoidCallback? onPalette;
  final VoidCallback? onMore;
  final bool showUndoRedo;

  @override
  Size get preferredSize => const Size.fromHeight(kZNoteBarHeight);

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    return Material(
      color: ZColors.bg,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: kZNoteBarHeight,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: ZSizes.hPad),
            child: Row(
              children: [
                ZRoundButton(
                  key: const ValueKey('zenda_note_back'),
                  icon: ZIcons.chevronLeft,
                  iconSize: 22,
                  onTap: onBack,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FutureBuilder<String>(
                    future: spaceName,
                    builder: (context, snapshot) => Text(
                      snapshot.data ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: zText(15.5, color: ZColors.textSecondary),
                    ),
                  ),
                ),
                if (onPalette != null) ...[
                  ZRoundButton(
                    key: const ValueKey('zenda_note_palette'),
                    icon: ZIcons.palette,
                    onTap: onPalette,
                  ),
                  const SizedBox(width: 8),
                ],
                if (showUndoRedo) ...[
                  const ZUndoRedoButtons(),
                  const SizedBox(width: 8),
                ],
                if (onMore != null)
                  ZRoundButton(
                    key: const ValueKey('zenda_note_more'),
                    icon: ZIcons.ellipsis,
                    onTap: onMore,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
