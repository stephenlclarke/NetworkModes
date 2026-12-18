import AppKit
import SwiftUI

@MainActor
final class StatusMenuController: NSObject, NSPopoverDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: 34)
    private let popover = NSPopover()
    private var nextWindow: (@MainActor () -> Void)?

    init(store: ProfileStore) {
        super.init()
        popover.behavior = .transient
        popover.delegate = self
        let host = NSHostingController(
            rootView: ModeMenuView(store: store, scrolls: true) { [weak self] show in
                self?.showAfterDismissal(show)
            }
        )
        host.sizingOptions = []
        popover.contentViewController = host

        if let button = item.button {
            let label = StatusLabelHost(rootView: ModeStatusLabel(store: store))
            label.translatesAutoresizingMaskIntoConstraints = false
            button.addSubview(label)
            NSLayoutConstraint.activate([
                label.centerXAnchor.constraint(equalTo: button.centerXAnchor),
                label.centerYAnchor.constraint(equalTo: button.centerYAnchor),
            ])
            button.target = self
            button.action = #selector(toggle)
            button.setAccessibilityLabel("Network Modes")
        }
    }

    @objc private func toggle() {
        if popover.isShown {
            popover.performClose(nil)
        } else if let button = item.button {
            // Keep the frame stable while status messages and profile rows change.
            let availableHeight = button.window?.screen?.visibleFrame.height ?? 440
            popover.contentSize = NSSize(width: 320, height: min(408, availableHeight - 32))
            let bottomEdge: NSRectEdge = button.isFlipped ? .maxY : .minY
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: bottomEdge)
        }
    }

    private func showAfterDismissal(_ show: @escaping @MainActor () -> Void) {
        nextWindow = show
        popover.performClose(nil)
    }

    func popoverDidClose(_: Notification) {
        for window in NSApp.windows where window.styleMask.contains(.titled) {
            if window.isMiniaturized {
                window.close()
            } else if window.isVisible {
                window.orderOut(nil)
            }
        }

        let show = nextWindow
        nextWindow = nil
        show?()
    }
}

private final class StatusLabelHost: NSHostingView<ModeStatusLabel> {
    override func hitTest(_: NSPoint) -> NSView? { nil }
}
