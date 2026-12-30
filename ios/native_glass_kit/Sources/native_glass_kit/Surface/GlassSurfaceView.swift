import Flutter
import UIKit

final class GlassSurfaceFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    MessagesPigeonCodec.shared
  }

  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?)
    -> FlutterPlatformView
  {
    // Dart only asks for this view on iOS 26+; the empty view is a safeguard.
    guard #available(iOS 26.0, *), let data = args as? GlassSurfaceData else {
      return EmptyPlatformView()
    }
    return GlassSurfacePlatformView(viewId: viewId, messenger: messenger, data: data)
  }
}

final class EmptyPlatformView: NSObject, FlutterPlatformView {
  private let emptyView = UIView()
  func view() -> UIView { emptyView }
}

@available(iOS 26.0, *)
final class GlassSurfacePlatformView: NSObject, FlutterPlatformView, GlassSurfaceHostApi {
  private let surface: GlassSurfaceView
  private let messenger: FlutterBinaryMessenger
  private let suffix: String

  init(viewId: Int64, messenger: FlutterBinaryMessenger, data: GlassSurfaceData) {
    self.messenger = messenger
    suffix = String(viewId)
    surface = GlassSurfaceView(data: data)
    super.init()

    let flutterApi = GlassSurfaceFlutterApi(
      binaryMessenger: messenger, messageChannelSuffix: suffix)
    surface.onTap = { id in flutterApi.onTap(shapeId: id) { _ in } }
    surface.onMoved = { id, motion in
      flutterApi.onMoved(shapeId: id, motion: motion) { _ in }
    }
    surface.onAppearanceChanged = { id, isDark in
      flutterApi.onAppearanceChanged(shapeId: id, isDark: isDark) { _ in }
    }
    // The messenger holds its handlers, so hand it a weak one.
    GlassSurfaceHostApiSetup.setUp(
      binaryMessenger: messenger, api: WeakSurfaceApi(self), messageChannelSuffix: suffix)
  }

  deinit {
    GlassSurfaceHostApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: suffix)
  }

  func view() -> UIView { surface }

  func update(data: GlassSurfaceData) throws { surface.data = data }

  private final class WeakSurfaceApi: GlassSurfaceHostApi {
    weak var target: GlassSurfacePlatformView?
    init(_ target: GlassSurfacePlatformView) { self.target = target }
    func update(data: GlassSurfaceData) throws { try target?.update(data: data) }
  }
}

/// Draws every shape of a surface in one `UIGlassContainerEffect`, so shapes
/// near each other merge.
@available(iOS 26.0, *)
final class GlassSurfaceView: UIView {
  var onTap: ((Int64) -> Void)?
  var onAppearanceChanged: ((Int64, Bool) -> Void)?
  var onMoved: ((Int64, GlassMotionData) -> Void)?

  var data: GlassSurfaceData {
    didSet { apply() }
  }

  private let container = UIVisualEffectView()
  private var shapes: [Int64: GlassShapeView] = [:]
  private var trackers: [Int64: GlassMotionTracker] = [:]

  init(data: GlassSurfaceData) {
    self.data = data
    super.init(frame: .zero)
    backgroundColor = .clear
    addSubview(container)
    apply()
  }

  required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

  private func apply() {
    let style: UIUserInterfaceStyle = data.dark.map { $0 ? .dark : .light } ?? .unspecified
    if overrideUserInterfaceStyle != style { overrideUserInterfaceStyle = style }

    if (container.effect as? UIGlassContainerEffect)?.spacing != CGFloat(data.spacing) {
      let effect = UIGlassContainerEffect()
      effect.spacing = CGFloat(data.spacing)
      container.effect = effect
    }

    let ids = Set(data.shapes.map(\.id))
    for (id, view) in shapes where !ids.contains(id) {
      view.removeFromSuperview()
      shapes[id] = nil
      trackers[id] = nil
    }
    for shape in data.shapes {
      let view: GlassShapeView
      if let existing = shapes[shape.id] {
        view = existing
      } else {
        view = GlassShapeView()
        view.onTap = { [weak self] in self?.onTap?(shape.id) }
        view.onAppearanceChanged = { [weak self] in self?.onAppearanceChanged?(shape.id, $0) }
        shapes[shape.id] = view
        let tracker = GlassMotionTracker(glass: view, on: self)
        tracker.onMove = { [weak self] in self?.onMoved?(shape.id, $0) }
        trackers[shape.id] = tracker
        container.contentView.addSubview(view)
      }
      view.shape = shape
    }
    setNeedsLayout()
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    container.frame = bounds
    for shape in data.shapes {
      guard let view = shapes[shape.id] else { continue }
      let halo = CGFloat(data.halo)
      let rect =
        data.fill
        ? bounds.insetBy(dx: halo, dy: halo)
        : CGRect(x: shape.left, y: shape.top, width: shape.width, height: shape.height)
      // Flutter creates the view before it has a size. Glass that starts out
      // empty draws a wrong first frame, so it waits for a real one.
      let isReady = !rect.isNull && rect.width > 0 && rect.height > 0
      view.isHidden = !isReady
      if isReady && view.frame != rect { view.frame = rect }
    }
  }

  override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
    var isOnGlass = false
    for shape in data.shapes.reversed() {
      guard let view = shapes[shape.id], !view.isHidden, view.frame.contains(point) else {
        continue
      }
      isOnGlass = true
      if shape.interactive, let hit = view.hitTest(convert(point, to: view), with: event) {
        trackers[shape.id]?.start()
        return hit
      }
    }
    // On still glass, nil leaves the touch to Flutter, for what is drawn on
    // it. The halo and the gaps in a group aren't there at all.
    return isOnGlass ? nil : hitTestBelow(point, with: event)
  }
}

@available(iOS 26.0, *)
final class GlassShapeView: UIVisualEffectView {
  var onTap: (() -> Void)?
  var onAppearanceChanged: ((Bool) -> Void)?

  /// Glass passes its own light or dark look on to its content as a trait.
  private let appearanceProbe = UIView()

  var shape: GlassShapeData? {
    didSet {
      guard let shape else { return }
      applyEffect(shape, old: oldValue)
      applyCorners(shape, old: oldValue)
      isUserInteractionEnabled = shape.interactive
    }
  }

  init() {
    super.init(effect: nil)
    addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped)))
    contentView.addSubview(appearanceProbe)
    appearanceProbe.registerForTraitChanges([UITraitUserInterfaceStyle.self]) {
      [weak self] (probe: UIView, _: UITraitCollection) in
      self?.onAppearanceChanged?(probe.traitCollection.userInterfaceStyle == .dark)
    }
  }

  required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

  @objc private func tapped() { onTap?() }

  private func applyEffect(_ shape: GlassShapeData, old: GlassShapeData?) {
    if let old, effect != nil, old.style == shape.style, old.tint == shape.tint,
      old.interactive == shape.interactive
    {
      return
    }
    let glass = UIGlassEffect(style: shape.style == .clear ? .clear : .regular)
    glass.isInteractive = shape.interactive
    glass.tintColor = shape.tint.map { UIColor(argb: $0) }
    effect = glass
  }

  private func applyCorners(_ shape: GlassShapeData, old: GlassShapeData?) {
    if let old, old.capsule == shape.capsule, old.topLeft == shape.topLeft,
      old.topRight == shape.topRight, old.bottomLeft == shape.bottomLeft,
      old.bottomRight == shape.bottomRight
    {
      return
    }
    cornerConfiguration =
      shape.capsule
      ? .capsule()
      : .corners(
        topLeftRadius: .fixed(shape.topLeft), topRightRadius: .fixed(shape.topRight),
        bottomLeftRadius: .fixed(shape.bottomLeft), bottomRightRadius: .fixed(shape.bottomRight))
  }
}
