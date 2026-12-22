import UIKit

@available(iOS 26.0, *)
final class SwitchControl: UIView, GlassControl {
  private let events: GlassControlFlutterApi
  private let uiSwitch = UISwitch()
  private var shown: GlassSwitchData?

  init(events: GlassControlFlutterApi) {
    self.events = events
    super.init(frame: .zero)
    addSubview(uiSwitch)
    uiSwitch.addAction(
      UIAction { [weak self] _ in
        guard let self else { return }
        events.onToggled(value: uiSwitch.isOn) { _ in }
      }, for: .valueChanged)
  }

  required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

  func apply(_ data: GlassControlData) {
    guard let data = data as? GlassSwitchData else { return }
    if shown?.enabled != data.enabled { uiSwitch.isEnabled = data.enabled }
    if shown?.semanticLabel != data.semanticLabel {
      uiSwitch.accessibilityLabel = data.semanticLabel
    }
    if shown?.accent != data.accent {
      uiSwitch.onTintColor = data.accent.map { UIColor(argb: $0) }
    }
    shown = data
    if uiSwitch.isOn != data.value { uiSwitch.setOn(data.value, animated: window != nil) }
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    uiSwitch.center = CGPoint(x: bounds.midX, y: bounds.midY)
  }
}

@available(iOS 26.0, *)
final class SliderControl: UISlider, GlassControl {
  private var shown: GlassSliderData?

  init(events: GlassControlFlutterApi) {
    super.init(frame: .zero)
    addAction(
      UIAction { [weak self] _ in
        guard let self else { return }
        events.onSlide(value: Double(value), isFinal: false) { _ in }
      }, for: .valueChanged)
    addAction(
      UIAction { [weak self] _ in
        guard let self else { return }
        events.onSlide(value: Double(value), isFinal: true) { _ in }
      }, for: [.touchUpInside, .touchUpOutside, .touchCancel])
  }

  required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

  func apply(_ data: GlassControlData) {
    guard let data = data as? GlassSliderData else { return }
    if shown?.min != data.min { minimumValue = Float(data.min) }
    if shown?.max != data.max { maximumValue = Float(data.max) }
    if shown?.enabled != data.enabled { isEnabled = data.enabled }
    if shown?.semanticLabel != data.semanticLabel { accessibilityLabel = data.semanticLabel }
    if shown?.accent != data.accent {
      minimumTrackTintColor = data.accent.map { UIColor(argb: $0) }
    }
    shown = data
    // The finger wins: a value coming back from Dart is already old.
    if !isTracking && value != Float(data.value) { value = Float(data.value) }
  }
}

@available(iOS 26.0, *)
final class SegmentedControl: UISegmentedControl, GlassControl {
  private var segments: [GlassSegmentData] = []

  init(events: GlassControlFlutterApi) {
    super.init(frame: .zero)
    addAction(
      UIAction { [weak self] _ in
        guard let self else { return }
        events.onSelected(index: Int64(selectedSegmentIndex)) { _ in }
      }, for: .valueChanged)
  }

  required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

  func apply(_ data: GlassControlData) {
    guard let data = data as? GlassSegmentedData else { return }
    if segments != data.segments {
      segments = data.segments
      removeAllSegments()
      for (i, segment) in segments.enumerated() {
        if let image = segment.icon?.image {
          image.accessibilityLabel = segment.label
          insertSegment(with: image, at: i, animated: false)
        } else {
          insertSegment(withTitle: segment.label, at: i, animated: false)
        }
      }
    }
    if isEnabled != data.enabled { isEnabled = data.enabled }
    if selectedSegmentIndex != Int(data.selectedIndex) {
      selectedSegmentIndex = Int(data.selectedIndex)
    }
  }
}
