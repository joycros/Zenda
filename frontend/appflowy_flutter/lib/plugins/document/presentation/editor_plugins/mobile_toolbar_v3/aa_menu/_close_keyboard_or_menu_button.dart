import 'package:appflowy/zenda/zenda_style.dart';
import 'package:flowy_infra_ui/flowy_infra_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Zenda: hides the keyboard, or (circled X) closes the open menu.
class CloseKeyboardOrMenuButton extends StatelessWidget {
  const CloseKeyboardOrMenuButton({
    super.key,
    required this.onPressed,
    this.showMenuNotifier,
  });

  final VoidCallback onPressed;
  final ValueListenable<bool>? showMenuNotifier;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).brightness == Brightness.dark
        ? ZColors.text
        : const Color(0xFF1F2329);
    Widget icon(bool menu) => Icon(
          menu ? ZIcons.circleX : ZIcons.keyboard,
          key: ValueKey(
            menu ? 'zenda_toolbar_close_menu' : 'zenda_toolbar_hide_keyboard',
          ),
          size: 26,
          color: color,
        );
    return SizedBox(
      width: 62,
      height: 42,
      child: FlowyButton(
        text: showMenuNotifier == null
            ? icon(false)
            : ValueListenableBuilder<bool>(
                valueListenable: showMenuNotifier!,
                builder: (_, menu, __) => icon(menu),
              ),
        onTap: onPressed,
      ),
    );
  }
}
