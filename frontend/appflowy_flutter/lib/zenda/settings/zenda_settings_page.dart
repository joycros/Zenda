import 'package:appflowy/features/workspace/logic/workspace_bloc.dart';
import 'package:appflowy/startup/tasks/device_info_task.dart';
import 'package:appflowy/workspace/application/settings/appearance/appearance_cubit.dart';
import 'package:appflowy/workspace/application/settings/notifications/notification_settings_cubit.dart';
import 'package:appflowy/workspace/presentation/widgets/dialogs.dart';
import 'package:appflowy/zenda/export/zenda_export.dart';
import 'package:appflowy/zenda/workspace/zenda_workspace_sheets.dart';
import 'package:appflowy/zenda/zenda_style.dart';
import 'package:appflowy/zenda/zenda_utils.dart';
import 'package:appflowy_backend/protobuf/flowy-user/protobuf.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Zenda settings (ayarlar-taslak).
class ZendaSettingsPage extends StatelessWidget {
  const ZendaSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    final appearance = context.watch<AppearanceSettingsCubit>().state;
    final notifications = context.watch<NotificationSettingsCubit>().state;
    final workspaces = context.watch<UserWorkspaceBloc>().state;

    final theme = switch (appearance.themeMode) {
      ThemeMode.dark => zt('settings.themeDark'),
      ThemeMode.light => zt('settings.themeLight'),
      ThemeMode.system => zt('settings.themeSystem'),
    };
    final font = appearance.font.isEmpty || appearance.font == 'Inter'
        ? 'Inter'
        : appearance.font;
    final clock = appearance.timeFormat == UserTimeFormatPB.TwelveHour
        ? zt('settings.clock12')
        : zt('settings.clock24');
    final language = context.locale.languageCode == 'tr' ? 'Türkçe' : 'English';

    return ZPage(
      title: zt('settings.title'),
      children: [
        ZSectionTitle(zt('settings.appearance'), small: true),
        ZCard(
          children: [
            ZRow(
              key: const ValueKey('zenda_settings_theme'),
              icon: ZIcons.sunMoon,
              title: zt('settings.theme'),
              value: theme,
              onTap: () => _pick<ThemeMode>(
                context,
                title: zt('settings.theme'),
                current: appearance.themeMode,
                options: {
                  ThemeMode.dark: zt('settings.themeDark'),
                  ThemeMode.light: zt('settings.themeLight'),
                  ThemeMode.system: zt('settings.themeSystem'),
                },
                onPick: (v) =>
                    context.read<AppearanceSettingsCubit>().setThemeMode(v),
              ),
            ),
            ZRow(
              key: const ValueKey('zenda_settings_font'),
              icon: ZIcons.caseSensitive,
              title: zt('settings.font'),
              value: font,
              onTap: () => _pick<String>(
                context,
                title: zt('settings.font'),
                current: font,
                options: const {'Inter': 'Inter', 'Poppins': 'Poppins'},
                onPick: (v) => context
                    .read<AppearanceSettingsCubit>()
                    .setFontFamily(v == 'Inter' ? '' : v),
              ),
            ),
            ZRow(
              key: const ValueKey('zenda_settings_clock'),
              icon: ZIcons.calendarClock,
              title: zt('settings.dateTime'),
              value: clock,
              onTap: () => _pick<UserTimeFormatPB>(
                context,
                title: zt('settings.dateTime'),
                current: appearance.timeFormat,
                options: {
                  UserTimeFormatPB.TwentyFourHour: zt('settings.clock24'),
                  UserTimeFormatPB.TwelveHour: zt('settings.clock12'),
                },
                onPick: (v) =>
                    context.read<AppearanceSettingsCubit>().setTimeFormat(v),
              ),
            ),
          ],
        ),
        ZSectionTitle(zt('settings.general'), small: true),
        ZCard(
          children: [
            ZRow(
              key: const ValueKey('zenda_settings_language'),
              icon: ZIcons.globe,
              title: zt('settings.language'),
              value: language,
              onTap: () => _pick<String>(
                context,
                title: zt('settings.language'),
                current: context.locale.languageCode == 'tr' ? 'tr' : 'en',
                options: const {'tr': 'Türkçe', 'en': 'English'},
                onPick: (v) {
                  final locale = v == 'tr'
                      ? const Locale('tr', 'TR')
                      : const Locale('en', 'US');
                  context
                      .read<AppearanceSettingsCubit>()
                      .setLocale(context, locale);
                },
              ),
            ),
            ZRow(
              key: const ValueKey('zenda_settings_notifications'),
              icon: ZIcons.bell,
              title: zt('settings.notifications'),
              value: notifications.isNotificationsEnabled
                  ? zt('common.on')
                  : zt('common.off'),
              onTap: () => _pick<bool>(
                context,
                title: zt('settings.notifications'),
                subtitle: zt('settings.notificationsHint'),
                current: notifications.isNotificationsEnabled,
                options: {true: zt('common.on'), false: zt('common.off')},
                onPick: (v) {
                  final cubit = context.read<NotificationSettingsCubit>();
                  if (cubit.state.isNotificationsEnabled != v) {
                    cubit.toggleNotificationsEnabled();
                  }
                },
              ),
            ),
            ZRow(
              key: const ValueKey('zenda_settings_workspaces'),
              icon: ZIcons.layoutGrid,
              title: zt('settings.workspaces'),
              value: '${workspaces.workspaces.length}',
              onTap: () => showZWorkspaceSwitcher(context),
            ),
          ],
        ),
        ZSectionTitle(zt('settings.dataAbout'), small: true),
        ZCard(
          children: [
            ZRow(
              key: const ValueKey('zenda_settings_export'),
              icon: ZIcons.download,
              title: zt('common.export'),
              onTap: () async {
                final ws = workspaces.currentWorkspace;
                if (ws == null) return;
                final ok = await zExportWorkspace(
                  workspaceId: ws.workspaceId,
                  workspaceName: ws.name,
                  userId: workspaces.userProfile.id,
                );
                if (!ok) {
                  showToastNotification(
                    message: zt('common.exportFailed'),
                    type: ToastificationType.error,
                  );
                }
              },
            ),
            ZRow(
              key: const ValueKey('zenda_settings_about'),
              icon: ZIcons.info,
              title: zt('settings.about'),
              value: ApplicationInfo.applicationVersion,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const _AboutPage()),
              ),
            ),
            ZRow(
              key: const ValueKey('zenda_settings_licenses'),
              icon: ZIcons.scrollText,
              title: zt('settings.licenses'),
              onTap: () => showLicensePage(
                context: context,
                applicationName: 'Zenda',
                applicationVersion: ApplicationInfo.applicationVersion,
                applicationLegalese: zt('about.legal'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  void _pick<T>(
    BuildContext context, {
    required String title,
    String? subtitle,
    required T current,
    required Map<T, String> options,
    required void Function(T value) onPick,
  }) {
    showZMenuSheet(
      context,
      builder: (sheetContext) => [
        ZSheetHeader(title: title, subtitle: subtitle),
        ZMenuCard(
          dividerIndent: 16,
          children: options.entries
              .map(
                (e) => InkWell(
                  key: ValueKey('zenda_option_${e.value}'),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    onPick(e.key);
                  },
                  child: SizedBox(
                    height: 54,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          Expanded(child: Text(e.value, style: zText(16.5))),
                          if (e.key == current)
                            Icon(
                              ZIcons.check,
                              size: 22,
                              color: ZColors.text,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}

class _AboutPage extends StatelessWidget {
  const _AboutPage();

  @override
  Widget build(BuildContext context) {
    zWatchLocale(context);
    return ZPage(
      title: zt('settings.about'),
      children: [
        const SizedBox(height: 18),
        ZCard(
          children: [
            ZRow(
              icon: ZIcons.info,
              title: zt('about.version'),
              value:
                  '${ApplicationInfo.applicationVersion} (${ApplicationInfo.buildNumber})',
              chevron: false,
            ),
            ZRow(
              icon: ZIcons.scrollText,
              title: zt('about.license'),
              value: 'AGPL-3.0',
              chevron: false,
            ),
            ZRow(
              icon: ZIcons.user,
              title: zt('about.developer'),
              value: 'ArasWorks',
              chevron: false,
            ),
            ZRow(
              icon: ZIcons.code,
              title: zt('about.source'),
              subtitle: 'github.com/mericate/Zenda-II',
              chevron: false,
            ),
          ],
        ),
        Padding(
          padding:
              const EdgeInsets.fromLTRB(ZSizes.hPad + 4, 16, ZSizes.hPad, 0),
          child: Text(
            zt('about.text'),
            style: zText(14, color: ZColors.textSecondary, height: 1.45),
          ),
        ),
      ],
    );
  }
}
