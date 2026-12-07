import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/screens/settings_appearance_screen.dart';

/// Deep-link compatibility wrapper; palette, system color source, and tonal
/// style are consolidated directly inside [SettingsAppearanceScreen].
class SettingsAppearanceAccentScreen extends StatelessWidget {
  const SettingsAppearanceAccentScreen({this.isEmbedded = false, super.key});

  final bool isEmbedded;

  @override
  Widget build(BuildContext context) {
    return SettingsAppearanceScreen(isEmbedded: isEmbedded);
  }
}
