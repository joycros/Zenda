import 'package:appflowy/mobile/presentation/notifications/mobile_notifications_multiple_select_page.dart';
import 'package:appflowy/mobile/presentation/notifications/widgets/widgets.dart';
import 'package:appflowy/mobile/presentation/presentation.dart';
import 'package:appflowy/startup/startup.dart';
import 'package:appflowy/user/application/reminder/reminder_bloc.dart';
import 'package:appflowy/workspace/presentation/notifications/widgets/notification_tab_bar.dart';
import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:appflowy/zenda/zenda_style.dart';
import 'package:appflowy/zenda/zenda_utils.dart';

final PropertyValueNotifier<List<String>> mSelectedNotificationIds =
    PropertyValueNotifier([]);

class MobileNotificationsScreenV2 extends StatefulWidget {
  const MobileNotificationsScreenV2({super.key});

  static const routeName = '/notifications';

  @override
  State<MobileNotificationsScreenV2> createState() =>
      _MobileNotificationsScreenV2State();
}

class _MobileNotificationsScreenV2State
    extends State<MobileNotificationsScreenV2>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();

    mCurrentWorkspace.addListener(_onRefresh);
  }

  @override
  void dispose() {
    mCurrentWorkspace.removeListener(_onRefresh);

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    super.build(context);

    return BlocProvider<ReminderBloc>.value(
      value: getIt<ReminderBloc>(),
      child: ValueListenableBuilder(
        valueListenable: bottomNavigationBarType,
        builder: (_, value, __) {
          switch (value) {
            case BottomNavigationBarActionType.home:
              return const MobileNotificationsTab();
            case BottomNavigationBarActionType.notificationMultiSelect:
              return const MobileNotificationMultiSelect();
          }
        },
      ),
    );
  }

  void _onRefresh() => getIt<ReminderBloc>().add(const ReminderEvent.refresh());
}

/// Zenda: reminders only, one simple list (no mention tabs).
class MobileNotificationsTab extends StatelessWidget {
  const MobileNotificationsTab({super.key});

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    return Scaffold(
      backgroundColor: ZColors.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(ZSizes.hPad, 18, ZSizes.hPad, 10),
              child: Row(
                children: [
                  Expanded(child: ZLargeTitle(zt('notifications.title'))),
                  ZRoundButton(
                    key: const ValueKey('zenda_notifications_more'),
                    icon: ZIcons.ellipsis,
                    size: 44,
                    iconSize: 22,
                    onTap: () => _showMenu(context),
                  ),
                ],
              ),
            ),
            const Expanded(
              child: NotificationTab(tabType: NotificationTabType.inbox),
            ),
          ],
        ),
      ),
    );
  }

  void _showMenu(BuildContext context) {
    final bloc = getIt<ReminderBloc>();
    showZMenuSheet(
      context,
      builder: (sheetContext) => [
        ZSheetHeader(title: zt('notifications.title')),
        ZMenuCard(
          children: [
            ZMenuRow(
              icon: ZIcons.checkCheck,
              title: zt('notifications.markAllRead'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                bloc.add(const ReminderEvent.markAllRead());
              },
            ),
            ZMenuRow(
              icon: ZIcons.archive,
              title: zt('notifications.archiveAll'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                bloc.add(const ReminderEvent.archiveAll());
              },
            ),
          ],
        ),
      ],
    );
  }
}
