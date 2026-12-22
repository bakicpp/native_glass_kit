import 'dart:io';

/// The major iOS version, or null when not on iOS.
final int? iosMajorVersion = Platform.isIOS
    ? parseMajorVersion(Platform.operatingSystemVersion)
    : null;

/// Reads 26 out of `Version 26.5 (Build 23F77)`.
int? parseMajorVersion(String version) {
  final match = RegExp(r'\d+').firstMatch(version);
  return match == null ? null : int.parse(match[0]!);
}
