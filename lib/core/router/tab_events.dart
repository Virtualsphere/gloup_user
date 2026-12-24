import 'package:flutter/foundation.dart';

/// A tap on one of the bottom-menu tabs. Pages that stay alive behind the
/// tabs (Home, Bookings) listen to it to jump to the top or reload.
class TabTap {
  const TabTap(
      {required this.index, required this.wasCurrent, required this.serial});

  final int index;

  /// The tab was already the visible one when it was tapped.
  final bool wasCurrent;

  /// Increases on every tap, so listeners fire even for the same tab twice.
  final int serial;
}

abstract final class TabEvents {
  static final ValueNotifier<TabTap?> taps = ValueNotifier<TabTap?>(null);
  static int _serial = 0;

  static void tapped(int index, {required bool wasCurrent}) {
    taps.value =
        TabTap(index: index, wasCurrent: wasCurrent, serial: ++_serial);
  }
}
