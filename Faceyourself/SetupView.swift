import FaceyourselfCore
import SwiftUI

struct SetupView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var domainStore: DomainStore

    @State private var newDomain = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            header
            permissions
            appBehavior
            domains
            footer
        }
        .padding(24)
        .frame(minWidth: 520, minHeight: 680)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Faceyourself")
                .font(.largeTitle.weight(.semibold))
            Text("Shows a live camera pill near the notch only while a supported browser is on a configured social site. Video stays local and is never recorded.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var permissions: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Permissions")
                .font(.headline)

            HStack {
                VStack(alignment: .leading) {
                    Text("Camera")
                    Text(model.cameraPermissionStatus.label)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button("Request Access") {
                    model.actions.requestCameraAccess()
                }
            }

            HStack {
                VStack(alignment: .leading) {
                    Text("Browser Automation")
                    Text(model.automationMessage)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()

                Button("Check") {
                    model.actions.checkAutomation()
                }
            }
        }
    }

    private var appBehavior: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("App")
                .font(.headline)

            Toggle("Show in Dock", isOn: $model.showDockIcon)
        }
    }

    private var domains: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Social Domains")
                    .font(.headline)

                Spacer()

                Button("Reset") {
                    domainStore.resetToDefaults()
                }
            }

            List {
                ForEach(domainStore.domains, id: \.self) { domain in
                    HStack {
                        Text(domain)
                        Spacer()
                        Button {
                            domainStore.remove(domain)
                        } label: {
                            Image(systemName: "minus.circle")
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                        .help("Remove domain")
                    }
                }
            }
            .frame(minHeight: 210)

            HStack {
                TextField("Add domain", text: $newDomain)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(addDomain)

                Button("Add") {
                    addDomain()
                }
                .disabled(newDomain.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    private var footer: some View {
        HStack {
            Toggle("Pause detection", isOn: $model.isPaused)

            Spacer()

            Button("Done") {
                model.markSetupSeen()
                model.actions.closeSetup()
            }
            .keyboardShortcut(.defaultAction)
        }
    }

    private func addDomain() {
        domainStore.add(newDomain)
        newDomain = ""
    }
}
