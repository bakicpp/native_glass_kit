import UIKit

/// Tells how touched glass grows and stretches, frame by frame, for the Flutter
/// content on it to move along. UIKit only does that for its own views.
@available(iOS 26.0, *)
final class GlassMotionTracker {
  var onMove: ((GlassMotionData) -> Void)?

  private weak var glass: UIView?
  private weak var surface: UIView?
  private var link: CADisplayLink?
  private var last = GlassMotionData.still
  private var stillFrames = 0

  init(glass: UIView, on surface: UIView) {
    self.glass = glass
    self.surface = surface
  }

  deinit { link?.invalidate() }

  /// Call it when a finger comes down. Stops by itself once the glass is back.
  func start() {
    stillFrames = 0
    guard link == nil else { return }
    let link = CADisplayLink(target: WeakTarget(self), selector: #selector(WeakTarget.tick))
    link.add(to: .main, forMode: .common)
    self.link = link
  }

  private func tick() {
    guard let glass, let surface, surface.window != nil else { return stop() }
    if let motion = measure(glass, on: surface), !motion.isClose(to: last) {
      last = motion
      onMove?(motion)
    }
    // A tap reaches the glass late, and its spring swings through the middle.
    stillFrames = last.isClose(to: .still) ? stillFrames + 1 : 0
    if stillFrames > 45 { stop() }
  }

  private func stop() {
    link?.invalidate()
    link = nil
    if last != .still { onMove?(.still) }
    last = .still
  }

  private func measure(_ glass: UIView, on surface: UIView) -> GlassMotionData? {
    // While UIKit takes the glass out of its container or puts it back, the two
    // are in separate trees for a few frames, and converting between them is
    // off by where the surface is on the screen.
    guard let layer = glass.layer.presentation(), let root = surface.layer.presentation(),
      glass.bounds.width > 0, glass.bounds.height > 0,
      top(of: layer) === top(of: root)
    else { return nil }
    let now = layer.convert(layer.bounds, to: root)
    let rest = glass.convert(glass.bounds, to: surface)
    let motion = GlassMotionData(
      dx: now.midX - rest.midX, dy: now.midY - rest.midY,
      scaleX: now.width / rest.width, scaleY: now.height / rest.height)
    guard abs(motion.dx) < 40, abs(motion.dy) < 40 else { return nil }
    return motion
  }

  private func top(of layer: CALayer) -> CALayer {
    var top = layer
    while let next = top.superlayer { top = next }
    return top.model()
  }

  private final class WeakTarget {
    weak var tracker: GlassMotionTracker?
    init(_ tracker: GlassMotionTracker) { self.tracker = tracker }
    @objc func tick() { tracker?.tick() }
  }
}

extension GlassMotionData {
  static let still = GlassMotionData(dx: 0, dy: 0, scaleX: 1, scaleY: 1)

  func isClose(to other: GlassMotionData) -> Bool {
    abs(dx - other.dx) < 0.05 && abs(dy - other.dy) < 0.05
      && abs(scaleX - other.scaleX) < 0.002 && abs(scaleY - other.scaleY) < 0.002
  }
}
