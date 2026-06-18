import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var islandController: IslandController?
    private var statusItemController: StatusItemController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let controller = IslandController()
        islandController = controller
        statusItemController = StatusItemController(islandController: controller)

        DispatchQueue.main.async {
            controller.start()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        islandController?.destroy()
    }
}
