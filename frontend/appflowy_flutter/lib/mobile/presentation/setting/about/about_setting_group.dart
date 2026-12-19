import 'package:appflowy/generated/locale_keys.g.dart';
import 'package:appflowy/mobile/presentation/setting/widgets/mobile_setting_trailing.dart';
import 'package:appflowy/startup/tasks/device_info_task.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../widgets/widgets.dart';

/// Zenda: offline "About" section. No web links (privacy, terms); shows the
/// version and the open-source (AGPL-3.0) notice required by AppFlowy's
/// license.
class AboutSettingGroup extends StatelessWidget {
  const AboutSettingGroup({
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return MobileSettingGroup(
      groupTitle: LocaleKeys.settings_mobile_about.tr(),
      settingItemList: [
        MobileSettingItem(
          name: LocaleKeys.settings_mobile_version.tr(),
          trailing: MobileSettingTrailing(
            text:
                '${ApplicationInfo.applicationVersion} (${ApplicationInfo.buildNumber})',
            showArrow: false,
          ),
        ),
        MobileSettingItem(
          name: LocaleKeys.zenda_license.tr(),
          subtitle: Text(
            LocaleKeys.zenda_basedOnAppFlowy.tr(),
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).hintColor,
            ),
          ),
          trailing: MobileSettingTrailing(
            text: LocaleKeys.zenda_licenseValue.tr(),
            showArrow: false,
          ),
        ),
        MobileSettingItem(
          name: LocaleKeys.zenda_sourceCode.tr(),
          trailing: MobileSettingTrailing(
            text: 'github.com/mericate/Zenda-II',
            showArrow: false,
          ),
        ),
      ],
    );
  }
}
