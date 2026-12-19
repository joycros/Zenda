import 'package:appflowy/mobile/presentation/mobile_bottom_navigation_bar.dart';
import 'package:appflowy/shared/popup_menu/appflowy_popup_menu.dart';
import 'package:appflowy/startup/startup.dart';
import 'package:appflowy/startup/tasks/af_navigator_observer.dart';
import 'package:appflowy/user/application/reminder/reminder_bloc.dart';
import 'package:appflowy_backend/log.dart';
import 'package:appflowy/zenda/zenda_style.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'mobile_search_page.dart';

class MobileSearchTextfield extends StatefulWidget {
  const MobileSearchTextfield({
    super.key,
    this.onChanged,
    required this.hintText,
    required this.query,
    required this.focusNode,
  });

  final String hintText;
  final String query;
  final ValueChanged<String>? onChanged;
  final FocusNode focusNode;

  @override
  State<MobileSearchTextfield> createState() => _MobileSearchTextfieldState();
}

class _MobileSearchTextfieldState extends State<MobileSearchTextfield>
    with RouteAware {
  late final TextEditingController controller;

  FocusNode get focusNode => widget.focusNode;
  late String lastPage = bottomNavigationBarItemType.value ?? '';
  String lastText = '';

  @override
  void initState() {
    super.initState();
    controller = TextEditingController(text: widget.query);
    controller.addListener(() {
      if (!mounted) return;
      if (lastText != controller.text) {
        widget.onChanged?.call(controller.text);
        lastText = controller.text;
      }
    });
    bottomNavigationBarItemType.addListener(onBackOrLeave);
    makeSureHasFocus();
    getIt<AFNavigatorObserver>().addListener(onRoute);
  }

  @override
  void dispose() {
    controller.dispose();
    bottomNavigationBarItemType.removeListener(onBackOrLeave);
    getIt<AFNavigatorObserver>().removeListener(onRoute);

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Zenda: round back button and a soft grey search field (no blue border)
    return Padding(
      padding: const EdgeInsets.fromLTRB(ZSizes.hPad, 8, ZSizes.hPad, 4),
      child: ValueListenableBuilder(
        valueListenable: controller,
        builder: (context, _, __) {
          return Row(
            children: [
              ZRoundButton(
                key: const ValueKey('zenda_search_back'),
                icon: ZIcons.chevronLeft,
                iconSize: 22,
                onTap: () => _goBack(context),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  height: 44,
                  decoration: BoxDecoration(
                    color: ZColors.card,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const SizedBox(width: 12),
                      Icon(
                        ZIcons.search,
                        size: 20,
                        color: ZColors.textSecondary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          key: const ValueKey('zenda_search_field'),
                          focusNode: focusNode,
                          controller: controller,
                          textAlign: TextAlign.left,
                          style: zText(16.5),
                          cursorColor: ZColors.text,
                          decoration: InputDecoration(
                            isCollapsed: true,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            hintText: widget.hintText,
                            hintStyle: zText(16.5, color: ZColors.textMuted),
                          ),
                        ),
                      ),
                      if (controller.text.isNotEmpty)
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: controller.clear,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Icon(
                              ZIcons.circleX,
                              size: 20,
                              color: ZColors.textSecondary,
                            ),
                          ),
                        )
                      else
                        const SizedBox(width: 12),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _goBack(BuildContext context) {
    if (lastPage.isEmpty) return;
    // close the popup menu
    closePopupMenu();
    try {
      BottomNavigationBarItemType label =
          BottomNavigationBarItemType.values.byName(lastPage);
      if (label == BottomNavigationBarItemType.search) {
        label = BottomNavigationBarItemType.home;
      }
      if (label == BottomNavigationBarItemType.notification) {
        getIt<ReminderBloc>().add(const ReminderEvent.refresh());
      }
      bottomNavigationBarItemType.value = label.label;
      final routeName = label.routeName;
      if (routeName != null) GoRouter.of(context).go(routeName);
    } on ArgumentError {
      Log.error(
        'lastPage: [$lastPage] cannot be converted to BottomNavigationBarItemType',
      );
    }
  }

  Future<void> makeSureHasFocus() async {
    if (!mounted || focusNode.hasFocus) return;
    focusNode.requestFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      makeSureHasFocus();
    });
  }

  void onBackOrLeave() {
    final label = bottomNavigationBarItemType.value;
    if (label == BottomNavigationBarItemType.search.label) {
      focusNode.requestFocus();
    } else {
      focusNode.unfocus();
      controller.clear();
      lastPage = label ?? '';
    }
  }

  void onRoute(RouteInfo routeInfo) {
    final oldName = routeInfo.oldRoute?.settings.name;
    if (oldName != MobileSearchScreen.routeName) return;
    if (routeInfo is PushRouterInfo) {
      focusNode.unfocus();
    }
  }
}
