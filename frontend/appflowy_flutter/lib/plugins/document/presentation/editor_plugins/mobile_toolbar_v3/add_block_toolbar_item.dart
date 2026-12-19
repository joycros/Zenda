import 'dart:async';

import 'package:appflowy/generated/flowy_svgs.g.dart';
import 'package:appflowy/generated/locale_keys.g.dart';
import 'package:appflowy/mobile/presentation/base/type_option_menu_item.dart';
import 'package:appflowy/mobile/presentation/bottom_sheet/bottom_sheet.dart';
import 'package:appflowy/plugins/document/presentation/editor_plugins/mobile_toolbar_v3/aa_menu/_toolbar_theme.dart';
import 'package:appflowy/plugins/document/presentation/editor_plugins/plugins.dart';
import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import 'add_block_menu_item_builder.dart';
import 'package:appflowy/zenda/note/zenda_add_block_menu.dart';

@visibleForTesting
const addBlockToolbarItemKey = ValueKey('add_block_toolbar_item');

/// Which toolbar menu is open ('add' or 'aa'), so only its button is
/// highlighted.
final ValueNotifier<String?> zendaOpenToolbarMenu = ValueNotifier(null);

// Zenda: the "+" menu opens in the keyboard's place (ekle-menusu-taslak).
final addBlockToolbarItem = AppFlowyMobileToolbarItem(
  itemBuilder: (context, editorState, service, onMenu, __) {
    return AppFlowyMobileToolbarIconItem(
      key: addBlockToolbarItemKey,
      editorState: editorState,
      icon: FlowySvgs.m_toolbar_add_m,
      keepSelectedStatus: true,
      isSelected: () =>
          service.showMenuNotifier.value && zendaOpenToolbarMenu.value == 'add',
      onTap: () {
        zendaOpenToolbarMenu.value = 'add';
        onMenu?.call();
      },
    );
  },
  menuBuilder: (context, editorState, service) {
    final selection = editorState.selection;
    if (selection == null) {
      return const SizedBox.shrink();
    }
    return ZendaAddBlockMenu(
      editorState: editorState,
      selection: selection,
      service: service,
    );
  },
);

Future<bool?> showAddBlockMenu(
  BuildContext context, {
  required EditorState editorState,
  required Selection selection,
}) async =>
    showMobileBottomSheet<bool>(
      context,
      showHeader: true,
      showDragHandle: true,
      showCloseButton: true,
      title: LocaleKeys.button_add.tr(),
      barrierColor: Colors.transparent,
      backgroundColor:
          ToolbarColorExtension.of(context).toolbarMenuBackgroundColor,
      elevation: 20,
      enableDraggableScrollable: true,
      builder: (_) => Padding(
        padding: EdgeInsets.all(16 * context.scale),
        child: AddBlockMenu(selection: selection, editorState: editorState),
      ),
    );

class AddBlockMenu extends StatelessWidget {
  const AddBlockMenu({
    super.key,
    required this.selection,
    required this.editorState,
  });

  final Selection selection;
  final EditorState editorState;

  @override
  Widget build(BuildContext context) {
    final builder = AddBlockMenuItemBuilder(
      editorState: editorState,
      selection: selection,
    );
    return TypeOptionMenu<String>(
      values: builder.buildTypeOptionMenuItemValues(context),
      scaleFactor: context.scale,
    );
  }
}
