import 'package:appflowy/generated/locale_keys.g.dart';
import 'package:appflowy/workspace/application/command_palette/command_palette_bloc.dart';
import 'package:appflowy/workspace/application/view/view_ext.dart';
import 'package:appflowy_backend/protobuf/flowy-folder/view.pb.dart';
import 'package:appflowy_backend/protobuf/flowy-search/result.pb.dart';
import 'package:appflowy/zenda/zenda_style.dart';
import 'package:appflowy/zenda/zenda_utils.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'mobile_view_ancestors.dart';

class MobileSearchResultCell extends StatelessWidget {
  const MobileSearchResultCell({
    super.key,
    required this.item,
    this.query,
    this.view,
  });
  final SearchResultItem item;
  final ViewPB? view;
  final String? query;

  @override
  Widget build(BuildContext context) {
    // Zenda: icon in a grey rounded box, title, grey path (space / parent)
    final displayName = item.displayName.isEmpty
        ? LocaleKeys.menuAppHeader_defaultNewPageName.tr()
        : item.displayName;
    final titleStyle = zText(16);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          _icon(),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                RichText(
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  text: buildHighLightSpan(
                    content: displayName,
                    normal: titleStyle,
                    highlight: titleStyle.copyWith(
                      backgroundColor: ZColors.pill,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                buildPath(),
                ...buildSummary(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _icon() {
    final icon = view?.toSearchResultItem().icon ?? item.icon;
    if (icon.ty == ResultIconTypePB.Emoji && icon.value.isNotEmpty) {
      return SizedBox.square(
        dimension: ZSizes.iconBox,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: ZColors.box,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Center(
            child: Text(icon.value, style: const TextStyle(fontSize: 16)),
          ),
        ),
      );
    }
    final page = view;
    return ZIconBox(
      icon: page != null ? zPageIcon(page) : ZIcons.alignLeft,
    );
  }

  Widget buildPath() {
    return BlocProvider(
      key: ValueKey(item.id),
      create: (context) => ViewAncestorBloc(item.id),
      child: BlocBuilder<ViewAncestorBloc, ViewAncestorState>(
        builder: (context, state) {
          final ancestors = state.ancestor.ancestors;
          if (ancestors.isEmpty) return const SizedBox.shrink();
          List<String> displayPath = ancestors.map((e) => e.name).toList();
          if (ancestors.length > 2) {
            displayPath = [ancestors.first.name, '...', ancestors.last.name];
          }
          return Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              displayPath.join(' / '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: zText(13.5, color: ZColors.textSecondary),
            ),
          );
        },
      ),
    );
  }

  List<Widget> buildSummary() {
    if (item.content.isEmpty) return [];
    return [
      const SizedBox(height: 6),
      RichText(
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        text: buildHighLightSpan(
          content: item.content,
          normal: zText(13.5, color: ZColors.textSecondary),
          highlight: zText(13.5).copyWith(backgroundColor: ZColors.pill),
        ),
      ),
    ];
  }

  TextSpan buildHighLightSpan({
    required String content,
    required TextStyle normal,
    required TextStyle highlight,
  }) {
    final queryText = (query ?? '').trim();
    if (queryText.isEmpty) {
      return TextSpan(text: content, style: normal);
    }
    final contents = content.splitIncludeSeparator(queryText);
    return TextSpan(
      children: List.generate(contents.length, (index) {
        final content = contents[index];
        final isHighlight = content.toLowerCase() == queryText.toLowerCase();
        return TextSpan(
          text: content,
          style: isHighlight ? highlight : normal,
        );
      }),
    );
  }
}

extension ViewPBToSearchResultItem on ViewPB {
  SearchResultItem toSearchResultItem() {
    final hasIcon = icon.value.isNotEmpty;
    return SearchResultItem(
      id: id,
      displayName: nameOrDefault,
      icon: ResultIconPB(
        ty: hasIcon
            ? ResultIconTypePB.valueOf(icon.ty.value)
            : ResultIconTypePB.Icon,
        value: hasIcon ? icon.value : '${layout.value}',
      ),
      content: '',
    );
  }
}

extension StringSplitExtension on String {
  List<String> splitIncludeSeparator(String separator) {
    final splits =
        split(RegExp(RegExp.escape(separator), caseSensitive: false));
    final List<String> contents = [];
    int charIndex = 0;
    final seperatorLength = separator.length;
    for (int i = 0; i < splits.length; i++) {
      contents.add(splits[i]);
      charIndex += splits[i].length;
      if (i != splits.length - 1) {
        contents.add(substring(charIndex, charIndex + seperatorLength));
        charIndex += seperatorLength;
      }
    }
    return contents;
  }
}
