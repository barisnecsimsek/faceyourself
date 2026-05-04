import FaceyourselfCore
import SwiftUI

struct SetupView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var domainStore: DomainStore
    @ObservedObject var socialTimeCounter: SocialTimeCounter

    @State private var newDomain = ""

    private let background = Color(red: 0.13, green: 0.13, blue: 0.13)
    private let surface = Color(red: 0.17, green: 0.17, blue: 0.17)
    private let fieldSurface = Color(red: 0.12, green: 0.12, blue: 0.12)
    private let separator = Color.white.opacity(0.09)
    private let textPrimary = Color.white.opacity(0.92)
    private let textSecondary = Color.white.opacity(0.58)
    private let textTertiary = Color.white.opacity(0.42)
    private let accent = Color(red: 0.08, green: 0.58, blue: 0.38)

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    header
                    permissionsSection
                    appSection
                    domainsSection
                }
                .padding(.horizontal, 44)
                .padding(.top, 42)
                .padding(.bottom, 26)
                .frame(maxWidth: 720, alignment: .leading)
                .frame(maxWidth: .infinity)
            }

            footer
        }
        .background(background)
        .preferredColorScheme(.dark)
        .frame(minWidth: 680, minHeight: 580)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Faceyourself")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(textPrimary)

            Text("Show a small mirror near the notch while social browsing is active. Video stays local and is never recorded.")
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(textSecondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var permissionsSection: some View {
        settingsSection("Permissions") {
            actionRow(
                title: "Camera",
                subtitle: model.cameraPermissionStatus.label,
                statusTint: cameraStatusTint,
                buttonTitle: "Request Access",
                buttonSystemImage: "video.badge.plus"
            ) {
                model.actions.requestCameraAccess()
            }

            rowDivider

            actionRow(
                title: "Browser Automation",
                subtitle: model.automationMessage,
                statusTint: automationStatusTint,
                buttonTitle: "Check",
                buttonSystemImage: "arrow.clockwise"
            ) {
                model.actions.checkAutomation()
            }
        }
    }

    private var appSection: some View {
        settingsSection("App") {
            timerRow

            rowDivider

            toggleRow(
                title: "Show in Dock",
                subtitle: "Keep Faceyourself visible as a normal app.",
                isOn: $model.showDockIcon
            )

            rowDivider

            toggleRow(
                title: "Pause Detection",
                subtitle: "Temporarily stop showing the mirror on social sites.",
                isOn: $model.isPaused
            )
        }
    }

    private var timerRow: some View {
        HStack(alignment: .center, spacing: 18) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Social Timer")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(textPrimary)

                Text("Total time spent on configured social sites.")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(textSecondary)
            }

            Spacer(minLength: 18)

            Text(formattedElapsedTime)
                .font(.system(size: 18, weight: .regular, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(textPrimary)
                .frame(minWidth: 92, alignment: .trailing)

            Button {
                model.actions.resetSocialCounter()
            } label: {
                Label("Reset", systemImage: "arrow.counterclockwise")
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(socialTimeCounter.elapsedSeconds == 0)
        }
        .padding(.vertical, 14)
    }

    private var domainsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader(
                title: "Social Domains",
                subtitle: "\(domainStore.domains.count) configured"
            )

            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    TextField("Add domain", text: $newDomain)
                        .textFieldStyle(.plain)
                        .font(.system(size: 14, weight: .regular))
                        .foregroundStyle(textPrimary)
                        .padding(.horizontal, 12)
                        .frame(height: 40)
                        .background(fieldSurface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .onSubmit(addDomain)

                    Button {
                        addDomain()
                    } label: {
                        Label("Add", systemImage: "plus")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(trimmedNewDomain.isEmpty)
                }
                .padding(14)

                rowDivider

                ForEach(domainStore.domains, id: \.self) { domain in
                    domainRow(domain)

                    if domain != domainStore.domains.last {
                        rowDivider
                    }
                }

                rowDivider

                HStack {
                    Text("Restore the default social site list.")
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(textTertiary)

                    Spacer()

                    Button {
                        domainStore.resetToDefaults()
                    } label: {
                        Label("Reset Defaults", systemImage: "arrow.counterclockwise")
                    }
                    .buttonStyle(QuietButtonStyle())
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }
            .background(surface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
    }

    private func settingsSection<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader(title: title)

            VStack(spacing: 0) {
                content()
            }
            .padding(.horizontal, 16)
            .background(surface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
    }

    private func sectionHeader(title: String, subtitle: String? = nil) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(textPrimary)

            if let subtitle {
                Text(subtitle)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(textTertiary)
            }

            Spacer(minLength: 0)
        }
    }

    private func actionRow(
        title: String,
        subtitle: String,
        statusTint: Color,
        buttonTitle: String,
        buttonSystemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        HStack(alignment: .center, spacing: 18) {
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(textPrimary)

                HStack(spacing: 7) {
                    Circle()
                        .fill(statusTint)
                        .frame(width: 7, height: 7)

                    Text(subtitle)
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(textSecondary)
                        .lineLimit(2)
                }
            }

            Spacer(minLength: 18)

            Button(action: action) {
                Label(buttonTitle, systemImage: buttonSystemImage)
            }
            .buttonStyle(SecondaryButtonStyle())
        }
        .padding(.vertical, 14)
    }

    private func toggleRow(
        title: String,
        subtitle: String,
        isOn: Binding<Bool>
    ) -> some View {
        HStack(alignment: .center, spacing: 18) {
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(textPrimary)

                Text(subtitle)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(textSecondary)
            }

            Spacer(minLength: 18)

            Toggle("", isOn: isOn)
                .toggleStyle(.switch)
                .labelsHidden()
        }
        .padding(.vertical, 14)
    }

    private func domainRow(_ domain: String) -> some View {
        HStack(spacing: 12) {
            Text(domain)
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(textPrimary)

            Spacer()

            Button {
                domainStore.remove(domain)
            } label: {
                Image(systemName: "minus")
                    .font(.system(size: 13, weight: .semibold))
            }
            .buttonStyle(IconButtonStyle())
            .help("Remove domain")
        }
        .frame(height: 42)
        .padding(.horizontal, 14)
    }

    private var footer: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(model.isPaused ? Color.orange : accent)
                .frame(width: 8, height: 8)

            Text(model.isPaused ? "Detection paused" : "Detection running")
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(textSecondary)

            Spacer()

            Button {
                model.markSetupSeen()
                model.actions.closeSetup()
            } label: {
                Label("Done", systemImage: "checkmark")
            }
            .buttonStyle(PrimaryButtonStyle(accent: accent))
            .keyboardShortcut(.defaultAction)
        }
        .padding(.horizontal, 44)
        .padding(.vertical, 16)
        .background(background)
        .overlay(alignment: .top) {
            rowDivider
        }
    }

    private var rowDivider: some View {
        Rectangle()
            .fill(separator)
            .frame(height: 1)
    }

    private var cameraStatusTint: Color {
        switch model.cameraPermissionStatus {
        case .authorized:
            return accent
        case .denied, .restricted:
            return .red
        case .notDetermined:
            return .orange
        case .unknown:
            return textTertiary
        }
    }

    private var automationStatusTint: Color {
        let message = model.automationMessage.lowercased()

        if message.contains("can read") {
            return accent
        }

        if message.contains("needs") || message.contains("failed") || message.contains("permission") {
            return .orange
        }

        return textTertiary
    }

    private var trimmedNewDomain: String {
        newDomain.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var formattedElapsedTime: String {
        let totalSeconds = socialTimeCounter.elapsedSeconds
        let hours = totalSeconds / 3_600
        let minutes = (totalSeconds / 60) % 60
        let seconds = totalSeconds % 60

        return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    }

    private func addDomain() {
        domainStore.add(newDomain)
        newDomain = ""
    }
}

private struct PrimaryButtonStyle: ButtonStyle {
    let accent: Color
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .medium))
            .labelStyle(.titleAndIcon)
            .foregroundStyle(.white.opacity(isEnabled ? 0.94 : 0.38))
            .padding(.horizontal, 14)
            .frame(height: 38)
            .background(
                accent.opacity(isEnabled ? (configuration.isPressed ? 0.78 : 1) : 0.28),
                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
            .scaleEffect(configuration.isPressed && isEnabled ? 0.96 : 1)
    }
}

private struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .medium))
            .labelStyle(.titleAndIcon)
            .foregroundStyle(Color.white.opacity(isEnabled ? 0.86 : 0.34))
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(
                Color.white.opacity(isEnabled ? (configuration.isPressed ? 0.14 : 0.09) : 0.045),
                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
            .scaleEffect(configuration.isPressed && isEnabled ? 0.96 : 1)
    }
}

private struct QuietButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .medium))
            .labelStyle(.titleAndIcon)
            .foregroundStyle(Color.white.opacity(configuration.isPressed ? 0.78 : 0.58))
            .padding(.horizontal, 8)
            .frame(height: 36)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
    }
}

private struct IconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Color.white.opacity(configuration.isPressed ? 0.86 : 0.48))
            .frame(width: 40, height: 40)
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
    }
}
