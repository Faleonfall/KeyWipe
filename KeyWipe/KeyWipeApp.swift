import SwiftUI

@main
struct KeyWipeApp: App {
    @State private var controller = LockController()

    var body: some Scene {
        Window("KeyWipe", id: "main") {
            MainView(controller: controller)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .defaultSize(width: 360, height: 360)
    }
}
