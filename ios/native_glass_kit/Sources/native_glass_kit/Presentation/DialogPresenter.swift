import Flutter
import UIKit

/// Shows `UIAlertController`s over the Flutter app.
final class DialogPresenter: NSObject, GlassDialogHostApi {
  func show(data: GlassDialogData, completion: @escaping (Result<Int64?, Error>) -> Void) {
    guard let presenter = topViewController() else {
      completion(
        .failure(PigeonError(code: "no_view", message: "No view to present on", details: nil)))
      return
    }
    let alert = DismissReportingAlert(
      title: data.title, message: data.message,
      preferredStyle: data.isActionSheet ? .actionSheet : .alert)
    alert.finish = { completion(.success($0)) }
    if let dark = data.dark { alert.overrideUserInterfaceStyle = dark ? .dark : .light }
    for (i, action) in data.actions.enumerated() {
      let style: UIAlertAction.Style
      switch action.style {
      case .normal: style = .default
      case .cancel: style = .cancel
      case .destructive: style = .destructive
      }
      let item = UIAlertAction(title: action.label, style: style) { [weak alert] _ in
        alert?.report(Int64(i))
      }
      alert.addAction(item)
      if action.isPreferred { alert.preferredAction = item }
    }
    if let popover = alert.popoverPresentationController, let view = presenter.view {
      if let left = data.anchorLeft, let top = data.anchorTop, let width = data.anchorWidth,
        let height = data.anchorHeight
      {
        popover.sourceView = view
        popover.sourceRect = CGRect(x: left, y: top, width: width, height: height)
      } else if UIDevice.current.userInterfaceIdiom == .pad {
        // An iPad can't show an action sheet without a place to point at.
        popover.sourceView = view
        popover.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.maxY, width: 0, height: 0)
      }
    }
    presenter.present(alert, animated: true)
  }

  private func topViewController() -> UIViewController? {
    let windows = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .filter { $0.activationState == .foregroundActive || $0.activationState == .foregroundInactive }
      .flatMap(\.windows)
    var top = (windows.first(where: \.isKeyWindow) ?? windows.first)?.rootViewController
    while let next = top?.presentedViewController, !next.isBeingDismissed { top = next }
    return top
  }
}

/// Reports once: the chosen action, or nil when closed any other way.
private final class DismissReportingAlert: UIAlertController {
  var finish: ((Int64?) -> Void)?

  func report(_ index: Int64?) {
    finish?(index)
    finish = nil
  }

  override func viewDidDisappear(_ animated: Bool) {
    super.viewDidDisappear(animated)
    // An action's handler runs after this, so give it the chance to go first.
    if isBeingDismissed || presentingViewController == nil {
      DispatchQueue.main.async { self.report(nil) }
    }
  }
}
