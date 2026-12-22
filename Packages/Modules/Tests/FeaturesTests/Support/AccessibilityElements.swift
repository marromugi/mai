import UIKit

/// The accessibility element under `root` labelled `label`.
@MainActor
func element(labelled label: String, under root: NSObject) -> NSObject? {
  elements(under: root).first { $0.accessibilityLabel == label }
}

@MainActor
func elements(under root: NSObject) -> [NSObject] {
  var found: [NSObject] = []
  var pending = [root]
  while let next = pending.popLast(), found.count < 10_000 {
    found.append(next)
    if let elements = next.accessibilityElements as? [NSObject] {
      pending.append(contentsOf: elements)
    } else if let view = next as? UIView {
      pending.append(contentsOf: view.subviews)
    }
  }
  return found
}
