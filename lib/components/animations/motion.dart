import 'package:flutter/widgets.dart';

/// Animation durations, set to zero when Android asks for less motion
/// (accessibility setting "Remove animations").
class Motion {
  static bool reduced(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// [normal], or zero when animations are reduced.
  static Duration of(BuildContext context, Duration normal) => reduced(context) ? Duration.zero : normal;

  static const fast = Duration(milliseconds: 160);
  static const medium = Duration(milliseconds: 280);
  static const slow = Duration(milliseconds: 420);
}
