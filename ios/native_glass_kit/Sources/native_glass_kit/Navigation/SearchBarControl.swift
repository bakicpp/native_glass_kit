import UIKit

@available(iOS 26.0, *)
final class SearchBarControl: UISearchBar, GlassControl, UISearchBarDelegate {
  private let events: GlassControlFlutterApi
  private var showsCancel = false
  private var accent: Int64?
  private var hasJustEnded = false
  private var isAwaitingReturn = false

  init(events: GlassControlFlutterApi) {
    self.events = events
    super.init(frame: .zero)
    searchBarStyle = .minimal
    delegate = self
  }

  var margins: UIEdgeInsets { UIEdgeInsets(top: 0, left: 8, bottom: 0, right: 8) }

  required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

  func apply(_ data: GlassControlData) {
    guard let data = data as? GlassSearchBarData else { return }
    if placeholder != data.placeholder { placeholder = data.placeholder }
    if accent != data.accent {
      accent = data.accent
      tintColor = data.accent.map { UIColor(argb: $0) }
    }
    showsCancel = data.showsCancelButton
    // Replacing marked text would break typing in Chinese or Japanese.
    if text != data.text && searchTextField.markedTextRange == nil { text = data.text }
  }

  // The rising keyboard can push the bar out of a list for a frame, until Dart
  // has scrolled it back. Flutter takes the view off screen for that frame, and
  // UIKit ends the editing just before that. So the editing goes on if the bar
  // is back in a moment.
  override func willMove(toWindow newWindow: UIWindow?) {
    super.willMove(toWindow: newWindow)
    guard newWindow == nil, hasJustEnded else { return }
    isAwaitingReturn = true
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
      guard let self, isAwaitingReturn else { return }
      isAwaitingReturn = false
      endEditing()
    }
  }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    guard window != nil, isAwaitingReturn else { return }
    isAwaitingReturn = false
    becomeFirstResponder()
  }

  private func endEditing() {
    setShowsCancelButton(false, animated: window != nil)
    events.onFocusChanged(focused: false) { _ in }
  }

  func setFocus(_ focused: Bool) {
    if focused { becomeFirstResponder() } else { resignFirstResponder() }
  }

  func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
    events.onTextChanged(text: searchText) { _ in }
  }

  func searchBarTextDidBeginEditing(_ searchBar: UISearchBar) {
    if showsCancel { setShowsCancelButton(true, animated: true) }
    events.onFocusChanged(focused: true) { _ in }
  }

  func searchBarTextDidEndEditing(_ searchBar: UISearchBar) {
    hasJustEnded = true
    DispatchQueue.main.async { [weak self] in
      guard let self else { return }
      hasJustEnded = false
      if !isAwaitingReturn && !searchTextField.isFirstResponder { endEditing() }
    }
  }

  func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
    resignFirstResponder()
    events.onSubmitted(text: text ?? "") { _ in }
  }

  func searchBarCancelButtonClicked(_ searchBar: UISearchBar) {
    text = ""
    resignFirstResponder()
    events.onTextChanged(text: "") { _ in }
    events.onCancelled { _ in }
  }
}
