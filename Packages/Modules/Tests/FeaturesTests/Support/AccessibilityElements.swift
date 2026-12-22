import UIKit

/// The accessibility element under `root` labelled `label`.
@MainActor
func element(labelled label: String, under root: NSObject) -> NSObject? {
  elements(under: root).first { $0.accessibilityLabel == label }
}

/// Every accessibility element and view under `root`, `root` included.
@MainActor
func elements(under root: NSObject) -> [NSObject] {
  var found: [NSObject] = []
  var pending = [root]
  while let next = pending.popLast(), found.count < 10_000 {
    found.append(next)
    if let elements = next.accessibilityElements as? [NSObject] {
      pending.append(contentsOf: elements)
    }
    // Its subviews too: a text view's own elements leave out the views it holds.
    if let view = next as? UIView {
      pending.append(contentsOf: view.subviews)
    }
  }
  return found
}
