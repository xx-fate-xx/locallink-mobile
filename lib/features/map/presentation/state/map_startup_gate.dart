import 'package:flutter/foundation.dart';

/// Controls when map startup camera/bootstrap animations are allowed.
///
/// Keep this `false` while splash is visible so map platform views can warm up
/// in background without running entrance camera animations.
final ValueNotifier<bool> mapStartupAnimationGate = ValueNotifier<bool>(false);

/// Controls map render throttling when map tab is not active.
///
/// Keep this `true` while user is on non-map tabs to reduce background
/// platform-view pressure on weaker Android devices.
final ValueNotifier<bool> mapBackgroundThrottleGate = ValueNotifier<bool>(false);
