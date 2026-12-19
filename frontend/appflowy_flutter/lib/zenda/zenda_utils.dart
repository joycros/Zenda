import 'package:appflowy/workspace/application/view/view_service.dart';
import 'package:appflowy/zenda/zenda_style.dart';
import 'package:appflowy_backend/protobuf/flowy-folder/view.pb.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:fixnum/fixnum.dart';
import 'package:appflowy_result/appflowy_result.dart';
import 'package:appflowy/workspace/application/settings/appearance/appearance_cubit.dart';
import 'package:appflowy_backend/protobuf/flowy-user/protobuf.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Zenda translation (keys live under "zenda" in the translation files).
String zt(String key, {List<String>? args}) => 'zenda.$key'.tr(args: args);

/// Makes a widget rebuild when the app language changes.
void zWatchLocale(BuildContext context) {
  EasyLocalization.of(context);
  // rebuilt again once the new translations have been loaded
  Localizations.maybeLocaleOf(context);
}

/// Zenda plural translation ("1 page", "2 pages").
String zPlural(String key, num value) => 'zenda.$key'.plural(value);

/// First letter of a name, upper-cased for the current language.
String zLetter(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return '?';
  final first = String.fromCharCode(trimmed.runes.first);
  if (first == 'i') return 'İ';
  if (first == 'ı') return 'I';
  return first.toUpperCase();
}

/// Thin icons that a workspace can use instead of its letter.
const zWorkspaceIcons = <String, IconData>{
  'book': ZIcons.book,
  'school': ZIcons.graduationCap,
  'briefcase': ZIcons.briefcase,
  'home': ZIcons.house,
  'heart': ZIcons.heart,
  'star': ZIcons.star,
  'code': ZIcons.code,
  'music': ZIcons.music,
  'camera': ZIcons.camera,
  'palette': ZIcons.palette,
  'flask': ZIcons.flaskConical,
  'atom': ZIcons.atom,
  'globe': ZIcons.globe,
  'leaf': ZIcons.leaf,
  'coffee': ZIcons.coffee,
  'dumbbell': ZIcons.dumbbell,
  'plane': ZIcons.plane,
  'car': ZIcons.car,
  'gamepad': ZIcons.gamepad2,
  'calendar': ZIcons.calendar,
  'pen': ZIcons.penLine,
  'lightbulb': ZIcons.lightbulb,
  'rocket': ZIcons.rocket,
  'calculator': ZIcons.calculator,
  'film': ZIcons.film,
  'cart': ZIcons.shoppingCart,
  'users': ZIcons.users,
  'wallet': ZIcons.wallet,
  'sun': ZIcons.sun,
  'moon': ZIcons.moon,
};

const kZIconPrefix = 'zicon:';

/// The icon a workspace uses, or null when it shows its letter.
IconData? zWorkspaceIcon(String icon) {
  if (!icon.startsWith(kZIconPrefix)) return null;
  return zWorkspaceIcons[icon.substring(kZIconPrefix.length)];
}

/// Seconds or milliseconds since epoch to DateTime.
DateTime zTime(Int64 value) {
  final v = value.toInt();
  if (v > 100000000000) return DateTime.fromMillisecondsSinceEpoch(v);
  return DateTime.fromMillisecondsSinceEpoch(v * 1000);
}

String zHourMinute(BuildContext context, DateTime time) {
  // the clock setting of Zenda (Ayarlar > Tarih ve saat)
  final format = context.read<AppearanceSettingsCubit?>()?.state.timeFormat;
  final use24 = format != UserTimeFormatPB.TwelveHour;
  return DateFormat(use24 ? 'HH:mm' : 'h:mm a', context.locale.toLanguageTag())
      .format(time);
}

/// "şimdi", "5 dk önce", "2 sa önce", "dün", "3 gün önce", "12 Ara".
String zRelative(BuildContext context, DateTime time) {
  final diff = DateTime.now().difference(time);
  if (diff.inMinutes < 1) return zt('time.now');
  if (diff.inMinutes < 60) {
    return zt('time.minutesAgo', args: ['${diff.inMinutes}']);
  }
  if (diff.inHours < 24) return zt('time.hoursAgo', args: ['${diff.inHours}']);
  if (diff.inDays < 2) return zt('time.yesterday');
  if (diff.inDays < 7) return zt('time.daysAgo', args: ['${diff.inDays}']);
  return DateFormat('d MMM', context.locale.toLanguageTag()).format(time);
}

/// "12 Ara, 14:20" or "Bugün, 09:05".
String zDateTime(BuildContext context, DateTime time) {
  final now = DateTime.now();
  final hm = zHourMinute(context, time);
  if (now.year == time.year && now.month == time.month && now.day == time.day) {
    return '${zt('time.today')}, $hm';
  }
  final pattern = now.year == time.year ? 'd MMM' : 'd MMM y';
  return '${DateFormat(pattern, context.locale.toLanguageTag()).format(time)}, $hm';
}

/// Number of pages under a view (all levels).
Future<int> zCountPages(String viewId, {int depth = 0}) async {
  if (depth > 12) return 0;
  final children = await ViewBackendService.getChildViews(viewId: viewId)
      .fold((s) => s, (_) => <ViewPB>[]);
  var count = children.length;
  for (final child in children) {
    count += await zCountPages(child.id, depth: depth + 1);
  }
  return count;
}

/// A page tree flattened for lists: (view, depth).
Future<List<(ViewPB, int)>> zFlattenPages(String viewId,
    {int depth = 0}) async {
  if (depth > 12) return [];
  final children = await ViewBackendService.getChildViews(viewId: viewId)
      .fold((s) => s, (_) => <ViewPB>[]);
  final result = <(ViewPB, int)>[];
  for (final child in children) {
    result.add((child, depth));
    result.addAll(await zFlattenPages(child.id, depth: depth + 1));
  }
  return result;
}

/// Bumped after something on a pushed page may have changed the lists.
final ValueNotifier<int> zendaRefresh = ValueNotifier(0);

/// Icon for a page row.
IconData zPageIcon(ViewPB view) => switch (view.layout) {
      ViewLayoutPB.Grid => ZIcons.table,
      ViewLayoutPB.Board => ZIcons.layoutGrid,
      ViewLayoutPB.Calendar => ZIcons.calendar,
      _ => ZIcons.alignLeft,
    };

String zPageName(ViewPB view) =>
    view.name.trim().isEmpty ? zt('page.untitled') : view.name;

/// Ids of the pages that are in the trash of the open workspace. The home
/// screen hides them from "Recently opened" and "Favourites" at once.
final zendaTrashIds = ValueNotifier<Set<String>>(<String>{});
