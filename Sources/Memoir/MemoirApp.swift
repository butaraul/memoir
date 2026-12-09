import AppKit

@main
@MainActor
enum MemoirApp {
    static func main() {
        let app = NSApplication.shared
        let controller = AppController()
        app.setActivationPolicy(.accessory) // menu bar only, no Dock icon
        app.delegate = controller
        withExtendedLifetime(controller) { app.run() }
    }
}
