import UIKit

extension GlassIconData {
  var image: UIImage? {
    if let symbol { return UIImage(systemName: symbol) }
    guard let png, let image = UIImage(data: png.data, scale: scale) else { return nil }
    return image.withRenderingMode(isTemplate ? .alwaysTemplate : .alwaysOriginal)
  }
}
