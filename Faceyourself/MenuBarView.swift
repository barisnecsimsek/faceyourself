import SwiftUI

struct MenuBarView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        Toggle("Pause Detection", isOn: $model.isPaused)

        Divider()

        Button("Open Setup") {
            model.actions.showSetup()
        }

        Button("Test Overlay") {
            model.actions.showTestOverlay()
        }

        Button("Hide Overlay") {
            model.actions.hideTestOverlay()
        }

        Divider()

        Text(model.monitorMessage)

        if !model.lastObservedURL.isEmpty {
            Text(model.lastObservedURL)
                .lineLimit(1)
                .truncationMode(.middle)
        }

        Divider()

        Button("Quit Faceyourself") {
            model.actions.quit()
        }
        .keyboardShortcut("q")
    }
}
