import SwiftUI
import Testing
import UIKit

@testable import Features

@MainActor
struct EdgeSwipeBackTests {
  /// Opened on the list, the app's stack has the swipe's decision taken: it begins on a pushed
  /// page whose navigation bar is hidden, and not on the list, where there is no page to go back
  /// to.
  @Test func theSwipeBeginsOnAPushedPage() throws {
    let directory = try emptyDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let page = HostedPage(
      RootView(
        store: FileWritingStore(directory: directory),
        photoStore: PhotoStore(directory: directory.appending(path: "Photos"))))
    let stack = try #require(page.child(UINavigationController.self))
    let swipe = try #require(stack.interactivePopGestureRecognizer)
    #expect(swipe.isEnabled)
    #expect(try !begins(swipe))

    stack.pushViewController(UIViewController(), animated: false)
    stack.setNavigationBarHidden(true, animated: false)
    page.settle()
    #expect(swipe.isEnabled)
    #expect(try begins(swipe))

    stack.popViewController(animated: false)
    page.settle()
    #expect(try !begins(swipe))
  }

  /// Opened on a writing, the list never shown, the swipe begins on the writing page all the
  /// same, but not while its text is being typed in: leaving then would lose text still being
  /// composed.
  @Test func theSwipeWaitsWhileTheWritingIsTypedIn() async throws {
    let directory = try emptyDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let writings = FileWritingStore(directory: directory)
    let writing = Writing(title: "前から", body: Writing.sampleBody)
    try writings.save(writing)
    let page = HostedPage(
      RootView(
        store: writings, photoStore: PhotoStore(directory: directory.appending(path: "Photos")),
        path: [writing.id]))
    try await page.settle { !page.textViews.isEmpty }
    let stack = try #require(page.child(UINavigationController.self))
    let swipe = try #require(stack.interactivePopGestureRecognizer)
    let text = try #require(page.textViews.first)
    #expect(stack.viewControllers.count == 2)
    #expect(swipe.isEnabled)
    #expect(try begins(swipe))

    #expect(text.becomeFirstResponder())
    #expect(try !begins(swipe))

    #expect(text.resignFirstResponder())
    #expect(try begins(swipe))
  }

  /// While a push or pop is under way the swipe doesn't begin: a second one would leave the
  /// stack stuck.
  @Test func theSwipeWaitsForATransitionToEnd() throws {
    let stack = try shownStack()
    let swipe = try #require(stack.interactivePopGestureRecognizer)
    stack.pushViewController(UIViewController(), animated: false)
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
    #expect(try begins(swipe))

    stack.pushViewController(UIViewController(), animated: true)
    #expect(stack.transitionCoordinator != nil)
    #expect(try !begins(swipe))
  }

  /// The page's own gestures wait for the swipe to fail, so a drag from the edge isn't taken as
  /// a scroll or a selection as well; iOS's swipe from anywhere on the page is left to itself.
  @Test func thePagesGesturesWaitForTheSwipe() throws {
    let stack = try shownStack()
    let swipe = try #require(stack.interactivePopGestureRecognizer)
    let decides = try #require(swipe.delegate)
    #expect(
      decides.gestureRecognizer?(swipe, shouldBeRequiredToFailBy: UIPanGestureRecognizer()) == true)
    #expect(
      decides.gestureRecognizer?(swipe, shouldBeRequiredToFailBy: UILongPressGestureRecognizer())
        == true)
    let fromAnywhere = try #require(stack.interactiveContentPopGestureRecognizer)
    #expect(decides.gestureRecognizer?(swipe, shouldBeRequiredToFailBy: fromAnywhere) == false)
  }

  /// Each page shown asks for the decision to be taken; it is taken once and stays the same one.
  @Test func theDecisionIsTakenOnce() throws {
    let stack = try shownStack()
    let first = try #require(stack.interactivePopGestureRecognizer?.delegate)
    PopFromTheEdge.decide(for: stack)
    #expect(stack.interactivePopGestureRecognizer?.delegate === first)
  }

  /// Asked of whatever decides for the swipe now, and nothing here keeps that alive.
  private func begins(_ swipe: UIGestureRecognizer) throws -> Bool {
    let decides = try #require(swipe.delegate as? PopFromTheEdge)
    return decides.gestureRecognizerShouldBegin(swipe)
  }

  /// A stack in a window, with the swipe's decision taken.
  private func shownStack() throws -> UINavigationController {
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
    let stack = UINavigationController(rootViewController: UIViewController())
    window.rootViewController = stack
    window.makeKeyAndVisible()
    PopFromTheEdge.decide(for: stack)
    return stack
  }

  private func emptyDirectory() throws -> URL {
    FileManager.default.temporaryDirectory.appending(
      path: "EdgeSwipeBackTests-\(UUID().uuidString)", directoryHint: .isDirectory)
  }
}
