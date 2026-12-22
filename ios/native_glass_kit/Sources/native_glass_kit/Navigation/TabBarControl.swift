import UIKit

@available(iOS 26.0, *)
final class TabBarControl: UITabBar, GlassControl, UITabBarDelegate {
  private let events: GlassControlFlutterApi
  private var tabs: [GlassTabData] = []
  private var shown: GlassTabBarData?

  init(events: GlassControlFlutterApi) {
    self.events = events
    super.init(frame: .zero)
    delegate = self
    itemPositioning = .fill
  }

  // UIKit floats the bar this far from the edges it is given.
  var margins: UIEdgeInsets { UIEdgeInsets(top: 0, left: 21, bottom: 21, right: 21) }

  required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

  func apply(_ data: GlassControlData) {
    guard let data = data as? GlassTabBarData else { return }
    if shown == nil || shown?.accent != data.accent || shown?.tintsSelected != data.tintsSelected {
      // `.label` follows the glass between light and dark by itself.
      tintColor = data.tintsSelected ? data.accent.map { UIColor(argb: $0) } : .label
    }
    let showedLabels = shown?.showsLabels
    shown = data
    if tabs != data.tabs || showedLabels != data.showsLabels {
      if tabs.count == data.tabs.count, let items {
        // Same tabs, new content: keep the items, so nothing flashes.
        for (item, tab) in zip(items, data.tabs) { configure(item, tab) }
      } else {
        setItems(
          data.tabs.enumerated().map { i, tab in
            let item = UITabBarItem(title: nil, image: nil, tag: i)
            configure(item, tab)
            return item
          }, animated: false)
      }
      tabs = data.tabs
    }
    let index = Int(data.selectedIndex)
    if let items, items.indices.contains(index), selectedItem !== items[index] {
      selectedItem = items[index]
    }
  }

  private func configure(_ item: UITabBarItem, _ tab: GlassTabData) {
    item.title = shown?.showsLabels == false ? nil : tab.label
    item.accessibilityLabel = tab.label
    item.image = tab.icon.image
    item.selectedImage = (tab.selectedIcon ?? tab.icon).image
    item.badgeValue = tab.badge
  }

  // UIKit calls this for touches only, never for `selectedItem = `.
  func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
    events.onSelected(index: Int64(item.tag)) { _ in }
  }
}
