import SwiftUI
import Testing
import UIKit

@testable import Features

@MainActor
struct EdgeSwipeBackTests {
  /// The app's stack takes the swipe's decision: it begins on a pushed page whose navigation bar
  /// is hidden, as the writing page's is, and not on the list, where there is no page to go back to.
  @Test func theSwipeBeginsOnAPushedPage() throws {
    let directory = FileManager.default.temporaryDirectory.appending(
      path: "EdgeSwipeBackTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    defer { try? FileManager.default.removeItem(at: directory) }
    let page = HostedPage(
      RootView(
        store: FileWritingStore(directory: directory),
        photoStore: PhotoStore(directory: directory.appending(path: "Photos"))))
    let stack = try #require(page.child(UINavigationController.self))
    let swipe = try #require(stack.interactivePopGestureRecognizer)
    let decides = try #require(swipe.delegate as? PopFromTheEdge)
    #expect(swipe.isEnabled)
    #expect(!decides.gestureRecognizerShouldBegin(swipe))

    stack.pushViewController(UIViewController(), animated: false)
    stack.setNavigationBarHidden(true, animated: false)
    page.settle()
    #expect(swipe.isEnabled)
    #expect(decides.gestureRecognizerShouldBegin(swipe))

    stack.popViewController(animated: false)
    page.settle()
    #expect(!decides.gestureRecognizerShouldBegin(swipe))
  }

  /// While a push or pop is under way the swipe doesn't begin: a second one would leave the
  /// stack stuck.
  @Test func theSwipeWaitsForATransitionToEnd() throws {
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
    let stack = UINavigationController(rootViewController: UIViewController())
    window.rootViewController = stack
    window.makeKeyAndVisible()
    let decides = PopFromTheEdge(stack)
    let swipe = try #require(stack.interactivePopGestureRecognizer)
    stack.pushViewController(UIViewController(), animated: false)
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
    #expect(decides.gestureRecognizerShouldBegin(swipe))

    stack.pushViewController(UIViewController(), animated: true)
    #expect(stack.transitionCoordinator != nil)
    #expect(!decides.gestureRecognizerShouldBegin(swipe))
  }
}
