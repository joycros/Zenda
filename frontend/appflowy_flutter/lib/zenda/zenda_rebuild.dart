import 'package:flutter/widgets.dart';

bool _zRebuildScheduled = false;

/// Marks every widget for rebuild once the current frame is done (state is
/// kept, nothing is recreated). Used after a language or theme change,
/// because many Zenda widgets read texts and colours without depending on
/// the locale or the theme.
void zRebuildAllWidgets() {
  if (_zRebuildScheduled) return;
  _zRebuildScheduled = true;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    _zRebuildScheduled = false;
    void rebuild(Element element) {
      element.markNeedsBuild();
      element.visitChildren(rebuild);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(rebuild);
  });
  WidgetsBinding.instance.scheduleFrame();
}
