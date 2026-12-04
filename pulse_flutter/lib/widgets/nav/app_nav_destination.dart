import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/theme/app_symbols.dart';

/// Top-level destinations of the shell.
///
/// The one list behind the bottom bar, the side rail, the `/main/:tab` route
/// segment and the tab shortcuts. The order is the tab order.
enum AppNavDestination {
  chats(
    'chats',
    AppSymbols.chatBubble,
    AppSymbols.chatBubble,
    showsUnread: true,
  ),
  niosgram('niosgram', AppSymbols.gridView, AppSymbols.gridView),
  settings('settings', AppSymbols.settings, AppSymbols.settings);

  const AppNavDestination(
    this.route,
    this.icon,
    this.selectedIcon, {
    this.showsUnread = false,
  });

  /// Segment of `/main/<route>`.
  final String route;
  final IconData icon;
  final IconData selectedIcon;

  /// Whether the destination carries the total unread counter.
  final bool showsUnread;

  String label(BuildContext context) => switch (this) {
    AppNavDestination.chats => context.l10n.tabChats,
    AppNavDestination.niosgram => context.l10n.tabNiosgram,
    AppNavDestination.settings => context.l10n.tabSettings,
  };

  /// Destination of a route segment. `profile` is the old name of settings;
  /// anything unknown falls back to chats.
  static AppNavDestination fromRoute(String tab) => switch (tab) {
    'settings' || 'profile' => AppNavDestination.settings,
    'niosgram' => AppNavDestination.niosgram,
    _ => AppNavDestination.chats,
  };
}
