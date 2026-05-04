import SwiftUI

@main
struct FaceyourselfApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
            MenuBarView(model: appDelegate.appModel)
        } label: {
            Label(
                "Faceyourself",
                systemImage: appDelegate.appModel.isPaused ? "eye.slash" : "camera.viewfinder"
            )
        }
        .menuBarExtraStyle(.menu)
    }
}
