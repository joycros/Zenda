import 'dart:async';

import 'package:appflowy/generated/flowy_svgs.g.dart';
import 'package:appflowy/plugins/document/presentation/editor_plugins/mobile_toolbar_v3/add_block_menu_item_builder.dart';
import 'package:appflowy/plugins/document/presentation/editor_plugins/mobile_toolbar_v3/appflowy_mobile_toolbar.dart';
import 'package:appflowy/zenda/zenda_style.dart';
import 'package:appflowy/zenda/zenda_utils.dart';
import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:flutter/material.dart';

class _ZBlock {
  const _ZBlock(this.icon, this.label, this.basic, this.order);

  final Widget icon;
  final String label;
  final bool basic;
  final int order;
}

Widget _hIcon(String text) => Text(
      text,
      style: zText(17, weight: FontWeight.w700),
    );

/// Zenda look of every block that the "+" menu offers.
final Map<FlowySvgData, _ZBlock Function()> _zBlocks = {
  FlowySvgs.m_add_block_paragraph_s: () =>
      _ZBlock(const Icon(ZIcons.type), zt('blocks.text'), true, 0),
  FlowySvgs.m_add_block_h1_s: () =>
      _ZBlock(_hIcon('H1'), zt('blocks.heading1'), true, 1),
  FlowySvgs.m_add_block_h2_s: () =>
      _ZBlock(_hIcon('H2'), zt('blocks.heading2'), true, 2),
  FlowySvgs.m_add_block_h3_s: () =>
      _ZBlock(_hIcon('H3'), zt('blocks.heading3'), true, 3),
  FlowySvgs.m_add_block_bulleted_list_s: () =>
      _ZBlock(const Icon(ZIcons.list), zt('blocks.bulleted'), true, 4),
  FlowySvgs.m_add_block_numbered_list_s: () =>
      _ZBlock(const Icon(ZIcons.listOrdered), zt('blocks.numbered'), true, 5),
  FlowySvgs.m_add_block_checkbox_s: () =>
      _ZBlock(const Icon(ZIcons.squareCheck), zt('blocks.checkbox'), true, 6),
  FlowySvgs.m_add_block_toggle_s: () =>
      _ZBlock(const Icon(ZIcons.listCollapse), zt('blocks.toggle'), true, 7),
  FlowySvgs.m_add_block_quote_s: () =>
      _ZBlock(const Icon(ZIcons.textQuote), zt('blocks.quote'), true, 8),
  FlowySvgs.m_add_block_callout_s: () => _ZBlock(
      const Icon(ZIcons.rectangleEllipsis), zt('blocks.callout'), true, 9),
  FlowySvgs.slash_menu_icon_simple_table_s: () =>
      _ZBlock(const Icon(ZIcons.table), zt('blocks.table'), false, 10),
  FlowySvgs.m_add_block_image_s: () =>
      _ZBlock(const Icon(ZIcons.image), zt('blocks.image'), false, 11),
  FlowySvgs.m_add_block_photo_gallery_s: () =>
      _ZBlock(const Icon(ZIcons.images), zt('blocks.gallery'), false, 12),
  FlowySvgs.media_s: () =>
      _ZBlock(const Icon(ZIcons.paperclip), zt('blocks.file'), false, 13),
  FlowySvgs.m_add_block_divider_s: () =>
      _ZBlock(const Icon(ZIcons.minus), zt('blocks.divider'), false, 14),
  FlowySvgs.m_add_block_code_s: () =>
      _ZBlock(const Icon(ZIcons.code), zt('blocks.code'), false, 15),
  FlowySvgs.m_add_block_formula_s: () =>
      _ZBlock(const Icon(ZIcons.sigma), zt('blocks.math'), false, 16),
  FlowySvgs.toggle_heading1_s: () =>
      _ZBlock(_hIcon('▸1'), zt('blocks.toggleHeading1'), false, 17),
  FlowySvgs.toggle_heading2_s: () =>
      _ZBlock(_hIcon('▸2'), zt('blocks.toggleHeading2'), false, 18),
  FlowySvgs.toggle_heading3_s: () =>
      _ZBlock(_hIcon('▸3'), zt('blocks.toggleHeading3'), false, 19),
  FlowySvgs.m_add_block_date_s: () =>
      _ZBlock(const Icon(ZIcons.calendar), zt('blocks.date'), false, 20),
  FlowySvgs.icon_document_s: () =>
      _ZBlock(const Icon(ZIcons.fileText), zt('blocks.pageLink'), false, 21),
};

/// The "+" menu in the keyboard's place (ekle-menusu-taslak).
class ZendaAddBlockMenu extends StatelessWidget {
  const ZendaAddBlockMenu({
    super.key,
    required this.editorState,
    required this.selection,
    required this.service,
  });

  final EditorState editorState;
  final Selection selection;
  final AppFlowyMobileToolbarWidgetService service;

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    final builder = AddBlockMenuItemBuilder(
      editorState: editorState,
      selection: selection,
      onClose: () {
        service.closeItemMenu();
        // bring the keyboard back after the block is inserted
        Future.delayed(const Duration(milliseconds: 200), () {
          final selection = editorState.selection;
          if (selection != null && !editorState.isDisposed) {
            editorState.service.keyboardService?.enableKeyBoard(selection);
          }
        });
      },
    );
    final values = builder.buildTypeOptionMenuItemValues(context);
    final basic = <(_ZBlock, VoidCallback)>[];
    final other = <(_ZBlock, VoidCallback)>[];
    for (final value in values) {
      final make = _zBlocks[value.icon];
      final block = make?.call() ??
          _ZBlock(const Icon(ZIcons.squareDashed), value.text, false, 99);
      final entry = (block, () => value.onTap(context, value.value));
      (block.basic ? basic : other).add(entry);
    }
    basic.sort((a, b) => a.$1.order.compareTo(b.$1.order));
    other.sort((a, b) => a.$1.order.compareTo(b.$1.order));

    return ColoredBox(
      color: ZColors.card,
      child: ListView(
        key: const ValueKey('zenda_add_block_menu'),
        padding: EdgeInsets.fromLTRB(
          12,
          16,
          12,
          16 + MediaQuery.viewPaddingOf(context).bottom,
        ),
        children: [
          _header(zt('blocks.basic')),
          _grid(basic),
          if (other.isNotEmpty) ...[
            const SizedBox(height: 10),
            _header(zt('blocks.more')),
            _grid(other),
          ],
        ],
      ),
    );
  }

  Widget _header(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        child: Text(
          text,
          style: zText(14.5,
              weight: FontWeight.w500, color: ZColors.textSecondary),
        ),
      );

  Widget _grid(List<(_ZBlock, VoidCallback)> items) {
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += 2) {
      rows.add(
        Row(
          children: [
            Expanded(child: _item(items[i])),
            Expanded(
              child: i + 1 < items.length
                  ? _item(items[i + 1])
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      );
    }
    return Column(children: rows);
  }

  Widget _item((_ZBlock, VoidCallback) entry) {
    final (block, onTap) = entry;
    return InkWell(
      key: ValueKey('zenda_block_${block.label}'),
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: SizedBox(
        height: 52,
        child: Row(
          children: [
            const SizedBox(width: 10),
            SizedBox(
              width: 30,
              child: Center(
                child: IconTheme(
                  data: const IconThemeData(size: 22, color: ZColors.text),
                  child: block.icon,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                block.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: zText(16),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
