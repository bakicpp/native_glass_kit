import 'package:flutter/foundation.dart';

import 'ios_version_stub.dart' if (dart.library.io) 'ios_version_io.dart';

/// Tells whether this device draws Apple's own Liquid Glass.
abstract final class GlassSupport {
  /// Overrides [isNative], to see the fallback on iOS 26 or in tests.
  @visibleForTesting
  static bool? debugOverrideIsNative;

  /// True on iOS 26 and later. Everywhere else the package draws its frosted
  /// fallback in Flutter.
  static bool get isNative =>
      debugOverrideIsNative ?? ((iosMajorVersion ?? 0) >= 26);
}
