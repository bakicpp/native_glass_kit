import UIKit

@available(iOS 26.0, *)
final class MenuButtonControl: UIButton, GlassControl {
  private let events: GlassControlFlutterApi
  private var shown: GlassMenuButtonData?
  private var isOnGlass = false

  init(events: GlassControlFlutterApi) {
    self.events = events
    super.init(frame: .zero)
    showsMenuAsPrimaryAction = true
  }

  required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

  func setOnGlass(_ isOnGlass: Bool) {
    self.isOnGlass = isOnGlass
    shown = nil
  }

  func apply(_ data: GlassControlData) {
    guard let data = data as? GlassMenuButtonData else { return }
    if let shown, shown == data { return }
    shown = data
    var style: Configuration
    if isOnGlass {
      style = data.tint == nil ? .gray() : .filled()
      if data.tint == nil { style.baseForegroundColor = .label }
    } else {
      style = data.tint == nil ? .glass() : .prominentGlass()
    }
    style.baseBackgroundColor =
      data.tint.map { UIColor(argb: $0) } ?? (isOnGlass ? .secondarySystemFill : nil)
    style.image = data.icon?.image
    style.imagePadding = 8
    style.preferredSymbolConfigurationForImage = .init(pointSize: 17, weight: .medium)
    style.cornerStyle = .capsule
    style.contentInsets = .zero
    if let label = data.label {
      var title = AttributedString(label)
      title.font = .systemFont(ofSize: 17, weight: .medium)
      style.attributedTitle = title
    }
    configuration = style
    isEnabled = data.enabled
    accessibilityLabel = data.semanticLabel ?? data.label
    menu = UIMenu(children: elements(data.items))
  }

  private func elements(_ items: [GlassMenuItemData]) -> [UIMenuElement] {
    items.map { item in
      guard item.children.isEmpty else {
        var options: UIMenu.Options = item.isInline ? .displayInline : []
        if item.isDestructive { options.insert(.destructive) }
        return UIMenu(
          title: item.label, subtitle: item.subtitle, image: item.icon?.image, options: options,
          children: elements(item.children))
      }
      var attributes: UIMenuElement.Attributes = []
      if item.isDestructive { attributes.insert(.destructive) }
      if item.isDisabled { attributes.insert(.disabled) }
      return UIAction(
        title: item.label, subtitle: item.subtitle, image: item.icon?.image,
        attributes: attributes, state: item.isChecked ? .on : .off
      ) { [weak self] _ in self?.events.onSelected(index: item.id) { _ in } }
    }
  }
}
