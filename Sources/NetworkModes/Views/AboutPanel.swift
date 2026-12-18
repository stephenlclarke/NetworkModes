import AppKit

@MainActor
enum AboutPanel {
    static func show() {
        let bundle = Bundle.main
        let commit = bundle.object(forInfoDictionaryKey: "NetworkModesCommit") as? String ?? "Unavailable"
        let releaseDate = bundle.object(forInfoDictionaryKey: "NetworkModesReleaseDate") as? String ?? "Unreleased"
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        let credits = NSAttributedString(
            string: "info@xyzzy.engineering\n\nCommit\n\(commit)\n\nRelease date\n\(releaseDate)",
            attributes: [.paragraphStyle: paragraph, .font: NSFont.systemFont(ofSize: 11)]
        )

        NSApp.activate()
        NSApp.orderFrontStandardAboutPanel(options: [.credits: credits])
    }
}
