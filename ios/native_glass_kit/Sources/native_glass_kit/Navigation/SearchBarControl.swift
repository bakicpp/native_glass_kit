import UIKit

/// A search field on interactive glass, like SwiftUI's. The glass of a plain
/// `UISearchBar` doesn't answer to touch.
@available(iOS 26.0, *)
final class SearchBarControl: UIView, GlassControl, UITextFieldDelegate {
  private static let gap: CGFloat = 10

  private let events: GlassControlFlutterApi
  private let container: UIVisualEffectView
  private let glass: UIVisualEffectView
  private let field = UISearchTextField()
  private let cancelButton = UIButton(configuration: .glass())
  private var placeholder: String?
  private var accent: Int64?
  private var showsCancel = false
  private var isCancelShown = false
  private var hasJustEnded = false
  private var isAwaitingReturn = false

  init(events: GlassControlFlutterApi) {
    self.events = events
    let merging = UIGlassContainerEffect()
    merging.spacing = Self.gap - 2
    container = UIVisualEffectView(effect: merging)
    glass = UIVisualEffectView(effect: Self.interactiveGlass())
    super.init(frame: .zero)

    glass.cornerConfiguration = .capsule()
    field.borderStyle = .none
    field.backgroundColor = .clear
    field.returnKeyType = .search
    field.enablesReturnKeyAutomatically = true
    field.delegate = self
    field.accessibilityTraits.insert(.searchField)
    field.addAction(
      UIAction { [weak self] _ in
        guard let self else { return }
        self.events.onTextChanged(text: field.text ?? "") { _ in }
      }, for: .editingChanged)

    styleCancelButton(.glass())
    cancelButton.alpha = 0
    cancelButton.addAction(
      UIAction { [weak self] _ in self?.cancel() }, for: .primaryActionTriggered)

    glass.contentView.addSubview(field)
    container.contentView.addSubview(cancelButton)
    container.contentView.addSubview(glass)
    addSubview(container)
  }

  required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

  private static func interactiveGlass() -> UIGlassEffect {
    let effect = UIGlassEffect(style: .regular)
    effect.isInteractive = true
    return effect
  }

  private func styleCancelButton(_ base: UIButton.Configuration) {
    var style = base
    style.image = UIImage(systemName: "xmark")
    style.cornerStyle = .capsule
    style.contentInsets = .zero
    cancelButton.configuration = style
  }

  func setOnGlass(_ isOnGlass: Bool) {
    glass.effect = isOnGlass ? nil : Self.interactiveGlass()
    glass.contentView.backgroundColor = isOnGlass ? .secondarySystemFill : .clear
    glass.clipsToBounds = isOnGlass
    var flat = UIButton.Configuration.gray()
    flat.baseForegroundColor = .label
    flat.baseBackgroundColor = .secondarySystemFill
    styleCancelButton(isOnGlass ? flat : .glass())
  }

  func apply(_ data: GlassControlData) {
    guard let data = data as? GlassSearchBarData else { return }
    if placeholder != data.placeholder {
      placeholder = data.placeholder
      field.attributedPlaceholder = NSAttributedString(
        string: data.placeholder, attributes: [.foregroundColor: UIColor.secondaryLabel])
      field.accessibilityLabel = data.placeholder
    }
    if accent != data.accent {
      accent = data.accent
      field.tintColor = data.accent.map { UIColor(argb: $0) }
    }
    showsCancel = data.showsCancelButton
    // Replacing marked text would break typing in Chinese or Japanese.
    if field.text != data.text && field.markedTextRange == nil { field.text = data.text }
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    container.frame = bounds
    let size = bounds.height
    let taken = isCancelShown ? size + Self.gap : 0
    let isRtl = effectiveUserInterfaceLayoutDirection == .rightToLeft
    glass.frame = CGRect(
      x: isRtl ? taken : 0, y: 0, width: max(0, bounds.width - taken), height: size)
    // Hidden, the button waits under the end of the field.
    cancelButton.frame = CGRect(
      x: isRtl ? 0 : bounds.width - size, y: 0, width: size, height: size)
    field.frame = glass.bounds
  }

  private func setCancelShown(_ shown: Bool) {
    guard shown != isCancelShown else { return }
    isCancelShown = shown
    setNeedsLayout()
    let changes = {
      self.cancelButton.alpha = shown ? 1 : 0
      self.layoutIfNeeded()
    }
    guard window != nil else { return changes() }
    UIView.animate(
      springDuration: 0.4, bounce: 0.2, options: [.allowUserInteraction, .beginFromCurrentState],
      animations: changes)
  }

  // The rising keyboard can push the bar out of a list for a frame, until Dart
  // has scrolled it back. Flutter takes the view off screen for that frame, and
  // UIKit ends the editing just before that. So the editing goes on if the bar
  // is back in a moment.
  override func willMove(toWindow newWindow: UIWindow?) {
    super.willMove(toWindow: newWindow)
    guard newWindow == nil, hasJustEnded || field.isFirstResponder else { return }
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
    field.becomeFirstResponder()
  }

  private func endEditing() {
    setCancelShown(false)
    events.onFocusChanged(focused: false) { _ in }
  }

  private func cancel() {
    field.text = ""
    field.resignFirstResponder()
    events.onTextChanged(text: "") { _ in }
    events.onCancelled { _ in }
  }

  func setFocus(_ focused: Bool) {
    if focused { field.becomeFirstResponder() } else { field.resignFirstResponder() }
  }

  func textFieldDidBeginEditing(_ textField: UITextField) {
    if showsCancel { setCancelShown(true) }
    events.onFocusChanged(focused: true) { _ in }
  }

  func textFieldDidEndEditing(_ textField: UITextField) {
    hasJustEnded = true
    DispatchQueue.main.async { [weak self] in
      guard let self else { return }
      hasJustEnded = false
      if !isAwaitingReturn && !field.isFirstResponder { endEditing() }
    }
  }

  func textFieldShouldReturn(_ textField: UITextField) -> Bool {
    field.resignFirstResponder()
    events.onSubmitted(text: field.text ?? "") { _ in }
    return true
  }
}
