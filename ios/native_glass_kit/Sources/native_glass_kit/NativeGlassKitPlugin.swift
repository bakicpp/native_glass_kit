import Flutter
import UIKit

public class NativeGlassKitPlugin: NSObject, FlutterPlugin {
  public static func register(with registrar: FlutterPluginRegistrar) {
    // Not `WaitUntilTouchesEnded`: Flutter rejects a gesture on every view whose
    // bounds hold the touch, halo included, and that policy then drops the
    // next touch on the neighbour.
    registrar.register(
      GlassSurfaceFactory(messenger: registrar.messenger()),
      withId: "native_glass_kit/surface",
      gestureRecognizersBlockingPolicy:
        FlutterPlatformViewGestureRecognizersBlockingPolicyEager)
    registrar.register(
      GlassControlFactory(messenger: registrar.messenger()),
      withId: "native_glass_kit/control",
      gestureRecognizersBlockingPolicy:
        FlutterPlatformViewGestureRecognizersBlockingPolicyEager)
    GlassDialogHostApiSetup.setUp(
      binaryMessenger: registrar.messenger(), api: DialogPresenter())
  }
}
