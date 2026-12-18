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
        popover.contentViewController = NSHostingController(
            rootView: ModeMenuView(store: store) { [weak self] show in
                self?.showAfterDismissal(show)
            }
        )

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
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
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
