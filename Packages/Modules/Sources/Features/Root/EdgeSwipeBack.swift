import SwiftUI
import UIKit

extension View {
  /// Lets a swipe from the screen's leading edge go back from any page pushed on the navigation
  /// stack this view is in. iOS stops that swipe on a page that hides the navigation bar.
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
    private var pop: PopFromTheEdge?

    override func didMoveToWindow() {
      super.didMoveToWindow()
      guard pop == nil, window != nil else { return }
      let controllers = sequence(first: self as UIResponder, next: \.next)
        .compactMap { $0 as? UIViewController }
      guard let stack = controllers.first?.navigationController else { return }
      pop = PopFromTheEdge(stack)
    }
  }
}

/// Decides for `stack`'s edge swipe: it begins whenever there is a page to go back to and no
/// push or pop is under way. Holds for as long as it is kept; the swipe keeps it weakly.
final class PopFromTheEdge: NSObject, UIGestureRecognizerDelegate {
  private weak var stack: UINavigationController?

  init(_ stack: UINavigationController) {
    self.stack = stack
    super.init()
    stack.interactivePopGestureRecognizer?.delegate = self
    stack.interactivePopGestureRecognizer?.isEnabled = true
  }

  func gestureRecognizerShouldBegin(_ swipe: UIGestureRecognizer) -> Bool {
    guard let stack else { return false }
    return stack.viewControllers.count > 1 && stack.transitionCoordinator == nil
  }
}
