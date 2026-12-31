import 'package:flutter/material.dart';

extension StatsColors on ColorScheme {
  bool get _darkStats => brightness == Brightness.dark;

  Color get personalGoal => _darkStats ? const Color(0xFF89D6A3) : const Color(0xFF276749);
  Color get referenceGreen => _darkStats ? const Color(0xFF84BE9A) : const Color(0xFF35684D);

  /// A done exercise in the running training: its check, and the card behind it.
  Color get doneGreen => personalGoal;
  Color get doneCard => Color.alphaBlend(personalGoal.withValues(alpha: _darkStats ? .22 : .16), surfaceContainerLow);
  Color get referenceAmber => _darkStats ? const Color(0xFFC4A67D) : const Color(0xFF785C35);
  Color get balanceBand => referenceGreen.withValues(alpha: .17);

  // The live pulse chart: the set before the rest, and the time past the rest hatched.
  Color get pulseWork => _darkStats ? const Color(0xFF5C4A1A) : const Color(0xFFFFE4A1);
  Color get onPulseWork => _darkStats ? const Color(0xFFFFE4A1) : const Color(0xFF5C4300);
  Color get pulseHatch => const Color(0xFFE6A817).withValues(alpha: .45);

  Color get pulseColor => _darkStats ? const Color(0xFFF28B82) : const Color(0xFFC62828);

  Color get volumeColor => _darkStats ? const Color(0xFFB1C9DD) : const Color(0xFF415C72);
}
