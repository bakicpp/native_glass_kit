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
  private var showsTrack = true
  private var selectedColor: Int64?

  /// The segment that shows its selected picture.
  private var drawnAsSelected: Int?

  init(events: GlassControlFlutterApi) {
    super.init(frame: .zero)
    addAction(
      UIAction { [weak self] _ in
        guard let self else { return }
        drawSelection()
        events.onSelected(index: Int64(selectedSegmentIndex)) { _ in }
      }, for: .valueChanged)
  }

  required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

  func apply(_ data: GlassControlData) {
    guard let data = data as? GlassSegmentedData else { return }
    if segments != data.segments { show(data.segments) }
    if isEnabled != data.enabled { isEnabled = data.enabled }
    if selectedColor != data.selectedColor {
      selectedColor = data.selectedColor
      selectedSegmentTintColor = data.selectedColor.map { UIColor(argb: $0) }
    }
    if showsTrack != data.showsTrack {
      showsTrack = data.showsTrack
      setNeedsLayout()
    }
    if selectedSegmentIndex != Int(data.selectedIndex) {
      selectedSegmentIndex = Int(data.selectedIndex)
    }
    drawSelection()
  }

  private func show(_ new: [GlassSegmentData]) {
    let old = segments
    segments = new
    // Taking segments out ends a drag, so a new count only changes its own.
    if old.count != new.count {
      removeAllSegments()
      for i in new.indices { insertSegment(withTitle: nil, at: i, animated: false) }
      drawnAsSelected = nil
      for i in new.indices { draw(i, isSelected: false) }
    } else {
      for i in new.indices where old[i] != new[i] { draw(i, isSelected: i == drawnAsSelected) }
    }
  }

  private func drawSelection() {
    let selected = selectedSegmentIndex
    guard drawnAsSelected != selected else { return }
    let old = drawnAsSelected
    drawnAsSelected = selected
    for i in [old, selected].compactMap({ $0 }) where segments.indices.contains(i) {
      if segments[i].selectedIcon != nil { draw(i, isSelected: i == selected) }
    }
  }

  private func draw(_ i: Int, isSelected: Bool) {
    let segment = segments[i]
    let icon = isSelected ? segment.selectedIcon ?? segment.icon : segment.icon
    if let image = icon?.image {
      image.accessibilityLabel = segment.label
      setImage(image, forSegmentAt: i)
    } else {
      setTitle(segment.label, forSegmentAt: i)
    }
  }

  /// UIKit has no switch for its grey track. It is made of plain image views,
  /// one for each segment and one for each line between them.
  override func layoutSubviews() {
    super.layoutSubviews()
    let track = subviews.filter { type(of: $0) == UIImageView.self }
    for view in track where view.isHidden == showsTrack { view.isHidden = !showsTrack }
  }
}
