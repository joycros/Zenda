import 'package:flutter/material.dart';
import 'package:appflowy/zenda/zenda_utils.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';

/// Zenda colours, sizes and shared widgets.
///
/// The colours follow the app's theme (Settings > Tema: dark, light or
/// system). [ZColors.update] is called from the app's root builder with the
/// theme's brightness before any screen builds.
class ZPalette {
  const ZPalette({
    required this.brightness,
    required this.bg,
    required this.card,
    required this.box,
    required this.divider,
    required this.text,
    required this.textSecondary,
    required this.textMuted,
    required this.red,
    required this.pill,
    required this.bar,
    required this.sheet,
    required this.sheetCard,
    required this.sheetDivider,
    required this.handle,
    required this.onText,
  });

  final Brightness brightness;
  final Color bg;
  final Color card;
  final Color box;
  final Color divider;
  final Color text;
  final Color textSecondary;
  final Color textMuted;
  final Color red;
  final Color pill;
  final Color bar;
  final Color sheet;
  final Color sheetCard;
  final Color sheetDivider;
  final Color handle;

  /// Colour on top of a [text]-coloured fill (e.g. a white switch knob).
  final Color onText;

  static const dark = ZPalette(
    brightness: Brightness.dark,
    bg: Color(0xFF111111),
    card: Color(0xFF1C1C1C),
    box: Color(0xFF282828),
    divider: Color(0xFF2C2C2C),
    text: Color(0xFFFFFFFF),
    textSecondary: Color(0xFF9A9A9A),
    textMuted: Color(0xFF6E6E6E),
    red: Color.fromRGBO(235, 87, 87, 1),
    pill: Color(0xFF3A3A3A),
    bar: Color(0xE6161616),
    sheet: Color(0xFF1C1C1C),
    sheetCard: Color(0xFF262626),
    sheetDivider: Color(0xFF333333),
    handle: Color(0xFF4A4A4A),
    onText: Color(0xFF111111),
  );

  static const light = ZPalette(
    brightness: Brightness.light,
    bg: Color(0xFFFFFFFF),
    card: Color(0xFFF2F2F2),
    box: Color(0xFFE4E4E4),
    divider: Color(0xFFE2E2E2),
    text: Color(0xFF111111),
    textSecondary: Color(0xFF6B6B6B),
    textMuted: Color(0xFF9A9A9A),
    red: Color(0xFFE03E3E),
    pill: Color(0xFFE2E2E2),
    bar: Color(0xEBF7F7F7),
    sheet: Color(0xFFF2F2F2),
    sheetCard: Color(0xFFFFFFFF),
    sheetDivider: Color(0xFFE6E6E6),
    handle: Color(0xFFC8C8C8),
    onText: Color(0xFFFFFFFF),
  );
}

class ZColors {
  const ZColors._();

  static ZPalette _p = ZPalette.dark;

  static ZPalette get palette => _p;
  static bool get isDark => _p.brightness == Brightness.dark;

  /// Picks the palette for [brightness]. Returns true when it changed.
  static bool update(Brightness brightness) {
    final next =
        brightness == Brightness.dark ? ZPalette.dark : ZPalette.light;
    if (identical(next, _p)) return false;
    _p = next;
    return true;
  }

  static Color get bg => _p.bg;
  static Color get card => _p.card;
  static Color get box => _p.box;
  static Color get divider => _p.divider;
  static Color get text => _p.text;
  static Color get textSecondary => _p.textSecondary;
  static Color get textMuted => _p.textMuted;
  static Color get red => _p.red;
  static Color get pill => _p.pill;
  static Color get bar => _p.bar;
  static Color get onText => _p.onText;

  /// Status bar and navigation bar icons that are readable on [bg].
  /// The status bar has no grey band (Android's default is a dark tint).
  static SystemUiOverlayStyle get overlay => isDark
      ? SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.transparent,
        )
      : SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.transparent,
        );
}

class ZSizes {
  const ZSizes._();

  static const hPad = 20.0;
  static const radius = 18.0;
  static const rowHeight = 54.0;
  static const iconBox = 30.0;
}

const kZendaFont = 'Inter';

typedef ZIcons = LucideIcons300;

TextStyle zText(
  double size, {
  FontWeight weight = FontWeight.w400,
  Color? color,
  double? height,
}) =>
    TextStyle(
      fontFamily: kZendaFont,
      fontSize: size,
      fontWeight: weight,
      color: color ?? ZColors.text,
      height: height,
      letterSpacing: size >= 24 ? -0.4 : 0,
    );

/// Big bold page title ("Ayarlar", workspace name ...).
class ZLargeTitle extends StatelessWidget {
  const ZLargeTitle(this.text, {super.key, this.size = 30});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: zText(size, weight: FontWeight.w700),
    );
  }
}

/// Section header above a card ("Son açılanlar", "Alanlar").
class ZSectionTitle extends StatelessWidget {
  const ZSectionTitle(this.text, {super.key, this.small = false});

  final String text;

  /// Small grey caption (settings style) instead of bold white header.
  final bool small;

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        small ? ZSizes.hPad + 4 : ZSizes.hPad,
        small ? 22 : 28,
        ZSizes.hPad,
        small ? 8 : 12,
      ),
      child: Text(
        text,
        style: small
            ? zText(13.5, weight: FontWeight.w500, color: ZColors.textSecondary)
            : zText(18, weight: FontWeight.w600),
      ),
    );
  }
}

/// Round grey button (back, "…", X, palette, undo ...).
class ZRoundButton extends StatelessWidget {
  const ZRoundButton({
    super.key,
    required this.icon,
    this.onTap,
    this.size = 40,
    this.iconSize = 20,
    this.enabled = true,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final double iconSize;
  final bool enabled;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    final child = Material(
      color: ZColors.box,
      shape: CircleBorder(),
      child: InkWell(
        customBorder: CircleBorder(),
        onTap: enabled ? onTap : null,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(
            icon,
            size: iconSize,
            color: enabled ? ZColors.text : ZColors.textMuted,
          ),
        ),
      ),
    );
    if (tooltip == null) {
      return Semantics(button: true, enabled: enabled, child: child);
    }
    return Tooltip(message: tooltip!, child: child);
  }
}

/// Grey rounded box holding a letter or a thin icon.
class ZIconBox extends StatelessWidget {
  const ZIconBox({
    super.key,
    this.icon,
    this.letter,
    this.size = ZSizes.iconBox,
    this.iconColor,
  });

  final IconData? icon;
  final String? letter;
  final double size;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: ZColors.box,
        borderRadius: BorderRadius.circular(size * 0.27),
      ),
      child: icon != null
          ? Icon(icon, size: size * 0.6, color: iconColor ?? ZColors.text)
          : Text(
              (letter ?? '').isEmpty ? '?' : letter!,
              style: zText(size * 0.5, weight: FontWeight.w700),
            ),
    );
  }
}

/// A rounded card holding rows separated by thin dividers.
class ZCard extends StatelessWidget {
  const ZCard({
    super.key,
    required this.children,
    this.dividerIndent = 60,
    this.margin = const EdgeInsets.symmetric(horizontal: ZSizes.hPad),
  });

  final List<Widget> children;
  final double dividerIndent;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    final items = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        items.add(
          Padding(
            padding: EdgeInsets.only(left: dividerIndent),
            child:
                Divider(height: 1, thickness: 1, color: ZColors.divider),
          ),
        );
      }
      items.add(children[i]);
    }
    return Padding(
      padding: margin,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(ZSizes.radius),
        child: Material(
          color: ZColors.card,
          child: Column(mainAxisSize: MainAxisSize.min, children: items),
        ),
      ),
    );
  }
}

/// A row inside a [ZCard]: icon box, title, value, chevron.
class ZRow extends StatelessWidget {
  const ZRow({
    super.key,
    required this.title,
    this.icon,
    this.letter,
    this.leading,
    this.value,
    this.trailing,
    this.onTap,
    this.onLongPress,
    this.chevron = true,
    this.destructive = false,
    this.subtitle,
    this.subtitleColor,
  });

  final String title;
  final IconData? icon;
  final String? letter;
  final Widget? leading;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool chevron;
  final bool destructive;
  final String? subtitle;
  final Color? subtitleColor;

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    final color = destructive ? ZColors.red : ZColors.text;
    Widget? lead = leading;
    if (lead == null && (icon != null || letter != null)) {
      lead = destructive
          ? Icon(icon, size: 21, color: ZColors.red)
          : ZIconBox(icon: icon, letter: letter);
    }
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: subtitle == null ? ZSizes.rowHeight : 62,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            children: [
              if (lead != null) ...[
                SizedBox(width: 30, child: Center(child: lead)),
                const SizedBox(width: 16),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: zText(16.5, color: color),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: zText(
                          13,
                          color: subtitleColor ?? ZColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (value != null) ...[
                const SizedBox(width: 8),
                Text(
                  value!,
                  style: zText(15, color: ZColors.textSecondary),
                ),
              ],
              if (trailing != null) ...[
                const SizedBox(width: 8),
                trailing!,
              ],
              if (chevron && !destructive) ...[
                const SizedBox(width: 6),
                Icon(
                  ZIcons.chevronRight,
                  size: 18,
                  color: ZColors.textSecondary,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Grey-white switch used in Zenda menus.
class ZSwitch extends StatelessWidget {
  const ZSwitch({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    return Switch(
      value: value,
      onChanged: onChanged,
      activeColor: ZColors.bg,
      activeTrackColor: ZColors.text,
      inactiveThumbColor: ZColors.textSecondary,
      inactiveTrackColor: ZColors.box,
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    );
  }
}

/// Page scaffold: flat dark background, round back button and big title.
class ZPage extends StatelessWidget {
  const ZPage({
    super.key,
    required this.title,
    required this.children,
    this.actions = const [],
    this.showBack = true,
  });

  final String title;
  final List<Widget> children;
  final List<Widget> actions;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: ZColors.overlay,
      child: Scaffold(
        backgroundColor: ZColors.bg,
        body: SafeArea(
          bottom: false,
          child: ListView(
            padding: EdgeInsets.only(
              bottom: 32 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              Padding(
                padding:
                    const EdgeInsets.fromLTRB(ZSizes.hPad, 8, ZSizes.hPad, 0),
                child: Row(
                  children: [
                    if (showBack)
                      ZRoundButton(
                        key: const ValueKey('zenda_back'),
                        icon: ZIcons.chevronLeft,
                        iconSize: 22,
                        onTap: () => Navigator.of(context).maybePop(),
                      ),
                    const Spacer(),
                    ...actions,
                  ],
                ),
              ),
              Padding(
                padding:
                    const EdgeInsets.fromLTRB(ZSizes.hPad, 18, ZSizes.hPad, 4),
                child: ZLargeTitle(title),
              ),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens a Zenda styled bottom sheet that stays above the navigation bar.
Future<T?> showZSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    useRootNavigator: true,
    backgroundColor: ZColors.bg,
    barrierColor: ZColors.isDark ? Colors.black54 : Colors.black26,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.viewPaddingOf(context).bottom,
      ),
      child: builder(context),
    ),
  );
}

/// Sheet header: optional leading, bold title, round X on the right.
class ZSheetHeader extends StatelessWidget {
  const ZSheetHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.xOnLeft = false,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final bool xOnLeft;

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    final close = ZRoundButton(
      icon: ZIcons.x,
      size: 36,
      iconSize: 18,
      onTap: () => Navigator.of(context).pop(),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(ZSizes.hPad, 18, ZSizes.hPad, 14),
      child: Row(
        children: [
          if (xOnLeft) ...[close, const SizedBox(width: 14)],
          if (leading != null) ...[leading!, const SizedBox(width: 14)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: zText(xOnLeft ? 22 : 19, weight: FontWeight.w700),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: zText(13.5, color: ZColors.textSecondary),
                  ),
                ],
              ],
            ),
          ),
          if (!xOnLeft) close,
        ],
      ),
    );
  }
}

/// Zenda confirm dialog. Returns true when confirmed.
Future<bool> showZConfirm(
  BuildContext context, {
  required String title,
  String? message,
  required String confirmLabel,
  required String cancelLabel,
  bool destructive = true,
}) async {
  final result = await showDialog<bool>(
    context: context,
    useRootNavigator: true,
    builder: (context) => Dialog(
      backgroundColor: ZColors.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: zText(18, weight: FontWeight.w700)),
            if (message != null) ...[
              const SizedBox(height: 10),
              Text(
                message,
                style: zText(14.5, color: ZColors.textSecondary, height: 1.35),
              ),
            ],
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  key: const ValueKey('zenda_confirm_cancel'),
                  onPressed: () => Navigator.of(context).pop(false),
                  child: Text(
                    cancelLabel,
                    style: zText(15, color: ZColors.textSecondary),
                  ),
                ),
                const SizedBox(width: 4),
                TextButton(
                  key: const ValueKey('zenda_confirm_ok'),
                  onPressed: () => Navigator.of(context).pop(true),
                  child: Text(
                    confirmLabel,
                    style: zText(
                      15,
                      weight: FontWeight.w600,
                      color: destructive ? ZColors.red : ZColors.text,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  return result ?? false;
}

/// Zenda text input dialog (rename, new workspace ...).
Future<String?> showZTextInput(
  BuildContext context, {
  required String title,
  String initial = '',
  required String confirmLabel,
  required String cancelLabel,
  String? hint,
}) async {
  final controller = TextEditingController(text: initial);
  controller.selection =
      TextSelection(baseOffset: 0, extentOffset: initial.length);
  final result = await showDialog<String>(
    context: context,
    useRootNavigator: true,
    builder: (context) {
      void submit() {
        final text = controller.text.trim();
        if (text.isEmpty) return;
        Navigator.of(context).pop(text);
      }

      return Dialog(
        backgroundColor: ZColors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: zText(18, weight: FontWeight.w700)),
              const SizedBox(height: 14),
              TextField(
                key: const ValueKey('zenda_text_input'),
                controller: controller,
                autofocus: true,
                maxLength: 60,
                style: zText(16),
                cursorColor: ZColors.text,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => submit(),
                decoration: InputDecoration(
                  hintText: hint,
                  counterText: '',
                  hintStyle: zText(16, color: ZColors.textMuted),
                  filled: true,
                  fillColor: ZColors.box,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      cancelLabel,
                      style: zText(15, color: ZColors.textSecondary),
                    ),
                  ),
                  const SizedBox(width: 4),
                  TextButton(
                    key: const ValueKey('zenda_text_input_ok'),
                    onPressed: submit,
                    child: Text(
                      confirmLabel,
                      style: zText(15, weight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
  WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
  return result;
}

/// Menu sheet colours: the sheet is the card colour, cards inside it are
/// one step lighter.
class ZSheetColors {
  const ZSheetColors._();

  static Color get sheet => ZColors.palette.sheet;
  static Color get card => ZColors.palette.sheetCard;
  static Color get divider => ZColors.palette.sheetDivider;
}

/// Bottom sheet with a drag handle, background #1C1C1C. [builder] returns
/// the children (header and cards). It always clears the navigation bar.
Future<T?> showZMenuSheet<T>(
  BuildContext context, {
  required List<Widget> Function(BuildContext sheetContext) builder,
  bool scrollable = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    useRootNavigator: true,
    backgroundColor: ZSheetColors.sheet,
    barrierColor: ZColors.isDark ? Colors.black54 : Colors.black26,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (sheetContext) {
      final bottom = MediaQuery.viewPaddingOf(sheetContext).bottom +
          MediaQuery.viewInsetsOf(sheetContext).bottom;
      final children = builder(sheetContext);
      final content = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 10),
          Center(
            child: Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: ZColors.palette.handle,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          ...children,
          SizedBox(height: 20 + bottom),
        ],
      );
      return scrollable ? SingleChildScrollView(child: content) : content;
    },
  );
}

/// A card inside a menu sheet.
class ZMenuCard extends StatelessWidget {
  const ZMenuCard({
    super.key,
    required this.children,
    this.dividerIndent = 56,
  });

  final List<Widget> children;
  final double dividerIndent;

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    final items = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        items.add(
          Padding(
            padding: EdgeInsets.only(left: dividerIndent),
            child: Divider(
              height: 1,
              thickness: 1,
              color: ZSheetColors.divider,
            ),
          ),
        );
      }
      items.add(children[i]);
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(ZSizes.hPad, 0, ZSizes.hPad, 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(ZSizes.radius),
        child: Material(
          color: ZSheetColors.card,
          child: Column(mainAxisSize: MainAxisSize.min, children: items),
        ),
      ),
    );
  }
}

/// A row in a menu card: plain thin icon and a label.
class ZMenuRow extends StatelessWidget {
  const ZMenuRow({
    super.key,
    required this.icon,
    required this.title,
    this.onTap,
    this.trailing,
    this.destructive = false,
    this.subtitle,
    this.enabled = true,
  });

  final IconData icon;
  final String title;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool destructive;
  final String? subtitle;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    final color = !enabled
        ? ZColors.textMuted
        : destructive
            ? ZColors.red
            : ZColors.text;
    return InkWell(
      onTap: enabled ? onTap : null,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              SizedBox(width: 24, child: Icon(icon, size: 22, color: color)),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: zText(16.5, color: color),
                    ),
                    if (subtitle != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          subtitle!,
                          maxLines: 2,
                          style: zText(12.5, color: ZColors.textSecondary),
                        ),
                      ),
                  ],
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
        ),
      ),
    );
  }
}

const kZNoteBarHeight = 58.0;
