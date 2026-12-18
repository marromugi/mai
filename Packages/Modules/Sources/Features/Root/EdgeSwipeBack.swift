import ObjectiveC
import SwiftUI
import UIKit

extension View {
  /// Lets a swipe from the screen's leading edge go back from a page pushed on the navigation
  /// stack this view is in. iOS stops that swipe on a page that hides the navigation bar. Put on
  /// the stack's first page and on each page pushed, so that whichever is shown first sets it.
  func edgeSwipeBack() -> some View {
    background(EdgeSwipeBack())
  }
}

private struct EdgeSwipeBack: UIViewRepresentable {
  func makeUIView(context: Context) -> FindingView {
    FindingView()
  }

  func updateUIView(_ view: FindingView, context: Context) {}

  final class FindingView: UIView {
    override func didMoveToWindow() {
      super.didMoveToWindow()
      guard window != nil else { return }
      let controllers = sequence(first: self as UIResponder, next: \.next)
        .compactMap { $0 as? UIViewController }
      guard let stack = controllers.first?.navigationController else { return }
      PopFromTheEdge.decide(for: stack)
    }
  }
}

/// Decides for a stack's edge swipe. It begins when there is a page to go back to, no push or pop
/// is under way, and nothing on the page is being typed in: a page left with the keyboard up
/// loses text still being composed, which is why the writing page's back mark takes no taps then.
/// Every other gesture on the page waits for the swipe to fail, as under iOS's own decision.
final class PopFromTheEdge: NSObject, UIGestureRecognizerDelegate {
  private weak var stack: UINavigationController?

  /// Takes the decision for `stack`'s edge swipe, once; the stack keeps it.
  static func decide(for stack: UINavigationController) {
    guard objc_getAssociatedObject(stack, &kept) == nil else { return }
    let decides = PopFromTheEdge(stack)
    objc_setAssociatedObject(stack, &kept, decides, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    stack.interactivePopGestureRecognizer?.delegate = decides
    stack.interactivePopGestureRecognizer?.isEnabled = true
  }

  private init(_ stack: UINavigationController) {
    self.stack = stack
  }

  func gestureRecognizerShouldBegin(_ swipe: UIGestureRecognizer) -> Bool {
    guard let stack, stack.viewControllers.count > 1, stack.transitionCoordinator == nil else {
      return false
    }
    return stack.topViewController?.viewIfLoaded?.holdsFirstResponder != true
  }

  func gestureRecognizer(
    _ swipe: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer
  ) -> Bool {
    other !== stack?.interactiveContentPopGestureRecognizer
  }

  private nonisolated(unsafe) static var kept: UInt8 = 0
}

extension UIView {
  /// Whether this view or one inside it is the first responder.
  fileprivate var holdsFirstResponder: Bool {
    isFirstResponder || subviews.contains(where: \.holdsFirstResponder)
  }
}
