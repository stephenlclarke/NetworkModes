import AppKit
import SwiftUI

struct MenuWindowObserver: NSViewRepresentable {
    func makeNSView(context: Context) -> ObserverView { ObserverView() }

    func updateNSView(_ view: ObserverView, context: Context) {}

    final class ObserverView: NSView {
        private var visibility: NSKeyValueObservation?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            visibility = window?.observe(\.isVisible, options: [.old, .new]) { [weak self] _, change in
                guard change.oldValue == true, change.newValue == false else { return }
                // Window ordering and its observation run on AppKit's main thread.
                MainActor.assumeIsolated { self?.dismissOtherWindows() }
            }
        }

        private func dismissOtherWindows() {
            for other in NSApp.windows where other !== window {
                if other.isMiniaturized {
                    other.close()
                } else if other.isVisible {
                    other.orderOut(nil)
                }
            }
        }
    }
}
