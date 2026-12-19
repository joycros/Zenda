import 'package:appflowy/generated/flowy_svgs.g.dart';
import 'package:appflowy/generated/locale_keys.g.dart';
import 'package:appflowy/workspace/presentation/notifications/widgets/notification_tab_bar.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flowy_infra_ui/flowy_infra_ui.dart';
import 'package:flutter/material.dart';
import 'package:appflowy/zenda/zenda_style.dart';
import 'package:appflowy/zenda/zenda_utils.dart';

class EmptyNotification extends StatelessWidget {
  const EmptyNotification({
    super.key,
    required this.type,
  });

  final NotificationTabType type;

  @override
  Widget build(BuildContext context) {
    final title = switch (type) {
      NotificationTabType.inbox =>
        LocaleKeys.settings_notifications_emptyInbox_title.tr(),
      NotificationTabType.archive =>
        LocaleKeys.settings_notifications_emptyArchived_title.tr(),
      NotificationTabType.unread =>
        LocaleKeys.settings_notifications_emptyUnread_title.tr(),
    };
    final desc = switch (type) {
      NotificationTabType.inbox =>
        LocaleKeys.settings_notifications_emptyInbox_description.tr(),
      NotificationTabType.archive =>
        LocaleKeys.settings_notifications_emptyArchived_description.tr(),
      NotificationTabType.unread =>
        LocaleKeys.settings_notifications_emptyUnread_description.tr(),
    };
    // Zenda: reminders only.
    if (type == NotificationTabType.inbox) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 36),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const ZIconBox(icon: ZIcons.bell, size: 56),
            const VSpace(16.0),
            Text(
              zt('notifications.emptyTitle'),
              textAlign: TextAlign.center,
              style: zText(17, weight: FontWeight.w600),
            ),
            const VSpace(6.0),
            Text(
              zt('notifications.emptyText'),
              textAlign: TextAlign.center,
              style: zText(14.5, color: ZColors.textSecondary, height: 1.4),
            ),
            const VSpace(80.0),
          ],
        ),
      );
    }
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const FlowySvg(FlowySvgs.m_empty_notification_xl),
        const VSpace(12.0),
        FlowyText(
          title,
          fontSize: 16.0,
          figmaLineHeight: 24.0,
          fontWeight: FontWeight.w500,
        ),
        const VSpace(4.0),
        Opacity(
          opacity: 0.45,
          child: FlowyText(
            desc,
            fontSize: 15.0,
            figmaLineHeight: 22.0,
            fontWeight: FontWeight.w400,
          ),
        ),
      ],
    );
  }
}
