import Flutter
import UIKit

extension UIView {
  /// What a touch hits when this platform view isn't there.
  ///
  /// Flutter wraps every platform view in one that takes all touches in its
  /// bounds. Those bounds include the halo, which overlaps neighbours: without
  /// this, a button would lose its taps to the halo of the button next to it.
  func hitTestBelow(_ point: CGPoint, with event: UIEvent?) -> UIView? {
    // Platform views are children of the Flutter view controller's view.
    var layer = self
    while let parent = layer.superview {
      if parent.next is FlutterViewController {
        guard let index = parent.subviews.firstIndex(of: layer) else { return nil }
        for sibling in parent.subviews[..<index].reversed() {
          if let hit = sibling.hitTest(convert(point, to: sibling), with: event) { return hit }
        }
        return parent
      }
      layer = parent
    }
    return nil
  }
}
