import Flutter
import UIKit

final class GlassControlFactory: NSObject, FlutterPlatformViewFactory {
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
    guard #available(iOS 26.0, *), let config = args as? GlassControlConfig else {
      return EmptyPlatformView()
    }
    return GlassControlPlatformView(viewId: viewId, messenger: messenger, config: config)
  }
}

/// A UIKit control that shows [Data] and reports to Dart through `events`.
@available(iOS 26.0, *)
protocol GlassControl: UIView {
  /// Shows new data. Must not report changes it makes itself, and must only
  /// touch what is different: this also runs right after a tap, and setting a
  /// property to the value it has cuts off UIKit's animation.
  func apply(_ data: GlassControlData)
  func setFocus(_ focused: Bool)

  /// Draws its own glass flat from now on, or not. Comes before [apply].
  func setOnGlass(_ isOnGlass: Bool)

  /// Room UIKit leaves around the visible control, to line that up with the
  /// Flutter widget.
  var margins: UIEdgeInsets { get }
}

@available(iOS 26.0, *)
extension GlassControl {
  var margins: UIEdgeInsets { .zero }
  func setFocus(_ focused: Bool) {}
  func setOnGlass(_ isOnGlass: Bool) {}
}

@available(iOS 26.0, *)
final class GlassControlPlatformView: NSObject, FlutterPlatformView, GlassControlHostApi {
  private let host: GlassControlHostView
  private let messenger: FlutterBinaryMessenger
  private let suffix: String

  init(viewId: Int64, messenger: FlutterBinaryMessenger, config: GlassControlConfig) {
    self.messenger = messenger
    suffix = String(viewId)
    let events = GlassControlFlutterApi(binaryMessenger: messenger, messageChannelSuffix: suffix)
    host = GlassControlHostView(
      control: Self.makeControl(for: config.control, events: events), config: config)
    super.init()
    GlassControlHostApiSetup.setUp(
      binaryMessenger: messenger, api: WeakControlApi(self), messageChannelSuffix: suffix)
  }

  deinit {
    GlassControlHostApiSetup.setUp(
      binaryMessenger: messenger, api: nil, messageChannelSuffix: suffix)
  }

  private static func makeControl(for data: GlassControlData, events: GlassControlFlutterApi)
    -> GlassControl
  {
    switch data {
    case is GlassSwitchData: return SwitchControl(events: events)
    case is GlassSliderData: return SliderControl(events: events)
    case is GlassSegmentedData: return SegmentedControl(events: events)
    case is GlassTabBarData: return TabBarControl(events: events)
    case is GlassSearchBarData: return SearchBarControl(events: events)
    case is GlassMenuButtonData: return MenuButtonControl(events: events)
    default: fatalError("unknown control \(data)")
    }
  }

  func view() -> UIView { host }
  func update(config: GlassControlConfig) throws { host.config = config }
  func setFocus(focused: Bool) throws { host.control.setFocus(focused) }

  private final class WeakControlApi: GlassControlHostApi {
    weak var target: GlassControlPlatformView?
    init(_ target: GlassControlPlatformView) { self.target = target }
    func update(config: GlassControlConfig) throws { try target?.update(config: config) }
    func setFocus(focused: Bool) throws { try target?.setFocus(focused: focused) }
  }
}

/// Keeps a control inside its halo and passes theme and direction on to it.
@available(iOS 26.0, *)
final class GlassControlHostView: UIView {
  let control: GlassControl

  var config: GlassControlConfig {
    didSet { apply(old: oldValue) }
  }

  init(control: GlassControl, config: GlassControlConfig) {
    self.control = control
    self.config = config
    super.init(frame: .zero)
    backgroundColor = .clear
    addSubview(control)
    apply(old: nil)
  }

  required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

  private func apply(old: GlassControlConfig?) {
    if old == nil || old?.dark != config.dark {
      overrideUserInterfaceStyle = config.dark.map { $0 ? .dark : .light } ?? .unspecified
    }
    if old?.isRtl != config.isRtl {
      traitOverrides.layoutDirection = config.isRtl ? .rightToLeft : .leftToRight
      control.semanticContentAttribute = config.isRtl ? .forceRightToLeft : .forceLeftToRight
    }
    if old?.isOnGlass != config.isOnGlass { control.setOnGlass(config.isOnGlass) }
    control.apply(config.control)
    if old?.halo != config.halo { setNeedsLayout() }
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    let visible = bounds.insetBy(dx: config.halo, dy: config.halo)
    let isReady = !visible.isNull && visible.width > 0 && visible.height > 0
    control.isHidden = !isReady
    let margins = control.margins
    let rect = CGRect(
      x: visible.minX - margins.left, y: visible.minY - margins.top,
      width: visible.width + margins.left + margins.right,
      height: visible.height + margins.top + margins.bottom)
    if isReady && control.frame != rect { control.frame = rect }
  }

  override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
    guard !control.isHidden, bounds.insetBy(dx: config.halo, dy: config.halo).contains(point)
    else { return hitTestBelow(point, with: event) }
    return control.hitTest(convert(point, to: control), with: event)
  }
}
