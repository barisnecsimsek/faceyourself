import FaceyourselfCore
import SwiftUI

struct SetupView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var domainStore: DomainStore
    @ObservedObject var socialTimeCounter: SocialTimeCounter

    @State private var newDomain = ""

    private let accent = Color(red: 1.0, green: 0.33, blue: 0.28)
    private let backgroundTop = Color(red: 0.08, green: 0.085, blue: 0.09)
    private let backgroundBottom = Color(red: 0.045, green: 0.047, blue: 0.052)
    private let panelColor = Color.white.opacity(0.055)
    private let panelStroke = Color.white.opacity(0.085)
    private let quietText = Color.white.opacity(0.58)

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [backgroundTop, backgroundBottom],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            HStack(spacing: 0) {
                sidebar

                Divider()
                    .overlay(Color.white.opacity(0.08))

                mainContent
            }
        }
        .preferredColorScheme(.dark)
        .frame(minWidth: 760, minHeight: 620)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 14) {
                appMark

                VStack(alignment: .leading, spacing: 6) {
                    Text("Faceyourself")
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundStyle(.white)

                    Text("A camera mirror that appears only when social browsing is active.")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(quietText)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            VStack(spacing: 10) {
                sidebarStatusRow(
                    title: "Camera",
                    value: model.cameraPermissionStatus.label,
                    systemImage: cameraStatusIcon,
                    tint: cameraStatusTint
                )

                sidebarStatusRow(
                    title: "Automation",
                    value: automationStatusLabel,
                    systemImage: automationStatusIcon,
                    tint: automationStatusTint
                )

                sidebarStatusRow(
                    title: "Timer",
                    value: formattedElapsedTime,
                    systemImage: "timer",
                    tint: accent
                )
            }

            Spacer()

            Text("Video stays local and is never recorded.")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.46))
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 46)
        .padding(.horizontal, 24)
        .padding(.bottom, 24)
        .frame(width: 246)
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .background(Color.black.opacity(0.16))
    }

    private var appMark: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [accent, Color(red: 1.0, green: 0.58, blue: 0.30)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Image(systemName: "camera.viewfinder")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(.white)
        }
        .frame(width: 64, height: 64)
        .shadow(color: accent.opacity(0.28), radius: 18, x: 0, y: 10)
    }

    private func sidebarStatusRow(title: String, value: String, systemImage: String, tint: Color) -> some View {
        HStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 26, height: 26)
                .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.82))
                Text(value)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(quietText)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)
        }
        .padding(10)
        .background(panelColor, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(panelStroke, lineWidth: 1)
        )
    }

    private var mainContent: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    titleBlock
                    permissionsSection
                    appSection
                    domainsSection
                }
                .padding(.horizontal, 28)
                .padding(.top, 38)
                .padding(.bottom, 20)
            }

            footer
        }
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Settings")
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(.white)

            Text("Control browser detection, permissions, and the social sites that trigger the mirror.")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(quietText)
        }
    }

    private var permissionsSection: some View {
        settingsPanel(
            title: "Permissions",
            subtitle: "Faceyourself needs camera access and browser automation permission.",
            systemImage: "lock.shield"
        ) {
            VStack(spacing: 0) {
                actionRow(
                    title: "Camera",
                    subtitle: model.cameraPermissionStatus.label,
                    systemImage: cameraStatusIcon,
                    tint: cameraStatusTint,
                    buttonTitle: "Request",
                    buttonSystemImage: "video.badge.plus"
                ) {
                    model.actions.requestCameraAccess()
                }

                rowDivider

                actionRow(
                    title: "Browser Automation",
                    subtitle: model.automationMessage,
                    systemImage: automationStatusIcon,
                    tint: automationStatusTint,
                    buttonTitle: "Check",
                    buttonSystemImage: "arrow.clockwise"
                ) {
                    model.actions.checkAutomation()
                }
            }
        }
    }

    private var appSection: some View {
        settingsPanel(
            title: "App",
            subtitle: "Choose how Faceyourself appears on your Mac.",
            systemImage: "macwindow"
        ) {
            VStack(spacing: 0) {
                timerRow

                rowDivider

                toggleRow(
                    title: "Show in Dock",
                    subtitle: "Keep Faceyourself visible as a normal app.",
                    systemImage: "dock.rectangle",
                    isOn: $model.showDockIcon
                )

                rowDivider

                toggleRow(
                    title: "Pause Detection",
                    subtitle: "Temporarily stop showing the mirror on social sites.",
                    systemImage: "pause.circle",
                    isOn: $model.isPaused
                )
            }
        }
    }

    private var timerRow: some View {
        HStack(spacing: 12) {
            statusIcon(systemImage: "timer", tint: accent)

            VStack(alignment: .leading, spacing: 4) {
                Text("Social Timer")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))

                Text(formattedElapsedTime)
                    .font(.system(size: 18, weight: .medium, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.86))
            }

            Spacer(minLength: 16)

            Button {
                model.actions.resetSocialCounter()
            } label: {
                Label("Reset Timer", systemImage: "arrow.counterclockwise")
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(socialTimeCounter.elapsedSeconds == 0)
        }
        .padding(.vertical, 10)
    }

    private var domainsSection: some View {
        settingsPanel(
            title: "Social Domains",
            subtitle: "\(domainStore.domains.count) configured triggers",
            systemImage: "globe"
        ) {
            VStack(spacing: 14) {
                HStack(spacing: 10) {
                    TextField("Add domain", text: $newDomain)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13, weight: .medium))
                        .padding(.horizontal, 12)
                        .frame(height: 40)
                        .background(Color.black.opacity(0.24), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(Color.white.opacity(0.08), lineWidth: 1)
                        )
                        .onSubmit(addDomain)

                    Button {
                        addDomain()
                    } label: {
                        Label("Add", systemImage: "plus")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(trimmedNewDomain.isEmpty)
                }

                VStack(spacing: 0) {
                    ForEach(domainStore.domains, id: \.self) { domain in
                        domainRow(domain)

                        if domain != domainStore.domains.last {
                            rowDivider
                                .padding(.leading, 42)
                        }
                    }
                }
                .background(Color.black.opacity(0.16), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.white.opacity(0.07), lineWidth: 1)
                )

                HStack {
                    Spacer()

                    Button {
                        domainStore.resetToDefaults()
                    } label: {
                        Label("Reset Defaults", systemImage: "arrow.counterclockwise")
                    }
                    .buttonStyle(QuietButtonStyle())
                }
            }
        }
    }

    private func settingsPanel<Content: View>(
        title: String,
        subtitle: String,
        systemImage: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: systemImage)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(accent)
                    .frame(width: 30, height: 30)
                    .background(accent.opacity(0.13), in: RoundedRectangle(cornerRadius: 9, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)

                    Text(subtitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(quietText)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)
            }

            content()
        }
        .padding(18)
        .background(panelColor, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(panelStroke, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.22), radius: 18, x: 0, y: 14)
    }

    private func actionRow(
        title: String,
        subtitle: String,
        systemImage: String,
        tint: Color,
        buttonTitle: String,
        buttonSystemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 12) {
            statusIcon(systemImage: systemImage, tint: tint)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))
                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(quietText)
                    .lineLimit(2)
            }

            Spacer(minLength: 16)

            Button(action: action) {
                Label(buttonTitle, systemImage: buttonSystemImage)
            }
            .buttonStyle(SecondaryButtonStyle())
        }
        .padding(.vertical, 10)
    }

    private func toggleRow(
        title: String,
        subtitle: String,
        systemImage: String,
        isOn: Binding<Bool>
    ) -> some View {
        HStack(spacing: 12) {
            statusIcon(systemImage: systemImage, tint: isOn.wrappedValue ? accent : Color.white.opacity(0.42))

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))
                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(quietText)
            }

            Spacer(minLength: 16)

            Toggle("", isOn: isOn)
                .toggleStyle(.switch)
                .labelsHidden()
        }
        .padding(.vertical, 10)
    }

    private func domainRow(_ domain: String) -> some View {
        HStack(spacing: 12) {
            Text(domainPrefix(for: domain))
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.white.opacity(0.82))
                .frame(width: 26, height: 26)
                .background(Color.white.opacity(0.075), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

            Text(domain)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white.opacity(0.88))

            Spacer()

            Button {
                domainStore.remove(domain)
            } label: {
                Image(systemName: "minus.circle.fill")
                    .font(.system(size: 15, weight: .semibold))
            }
            .buttonStyle(IconButtonStyle())
            .help("Remove domain")
        }
        .frame(height: 42)
        .padding(.horizontal, 10)
    }

    private func statusIcon(systemImage: String, tint: Color) -> some View {
        Image(systemName: systemImage)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: 30, height: 30)
            .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
    }

    private var footer: some View {
        HStack {
            HStack(spacing: 8) {
                Circle()
                    .fill(model.isPaused ? Color.orange : Color.green)
                    .frame(width: 8, height: 8)

                Text(model.isPaused ? "Detection paused" : "Detection running")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.76))
            }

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
        .padding(.horizontal, 28)
        .padding(.vertical, 16)
        .background(Color.black.opacity(0.22))
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(height: 1)
        }
    }

    private var rowDivider: some View {
        Rectangle()
            .fill(Color.white.opacity(0.07))
            .frame(height: 1)
    }

    private var cameraStatusTint: Color {
        switch model.cameraPermissionStatus {
        case .authorized:
            return .green
        case .denied, .restricted:
            return .red
        case .notDetermined:
            return .orange
        case .unknown:
            return .secondary
        }
    }

    private var cameraStatusIcon: String {
        switch model.cameraPermissionStatus {
        case .authorized:
            return "checkmark.circle.fill"
        case .denied, .restricted:
            return "xmark.circle.fill"
        case .notDetermined:
            return "questionmark.circle.fill"
        case .unknown:
            return "exclamationmark.circle.fill"
        }
    }

    private var automationStatusTint: Color {
        let message = model.automationMessage.lowercased()

        if message.contains("can read") {
            return .green
        }

        if message.contains("needs") || message.contains("failed") || message.contains("permission") {
            return .orange
        }

        return Color.white.opacity(0.5)
    }

    private var automationStatusIcon: String {
        model.automationMessage.lowercased().contains("can read")
            ? "checkmark.circle.fill"
            : "wand.and.stars"
    }

    private var automationStatusLabel: String {
        model.automationMessage
            .replacingOccurrences(of: "Automation can read ", with: "")
            .replacingOccurrences(of: ".", with: "")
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

    private func domainPrefix(for domain: String) -> String {
        String(domain.prefix(1)).uppercased()
    }

    private func addDomain() {
        domainStore.add(newDomain)
        newDomain = ""
    }
}

private struct PrimaryButtonStyle: ButtonStyle {
    let accent: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .labelStyle(.titleAndIcon)
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .frame(height: 40)
            .background(
                LinearGradient(
                    colors: [accent, Color(red: 1.0, green: 0.48, blue: 0.30)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .shadow(color: accent.opacity(0.28), radius: 12, x: 0, y: 8)
    }
}

private struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .labelStyle(.titleAndIcon)
            .foregroundStyle(isEnabled ? Color.white.opacity(0.88) : Color.white.opacity(0.35))
            .padding(.horizontal, 12)
            .frame(height: 38)
            .background(
                Color.white.opacity(isEnabled ? (configuration.isPressed ? 0.12 : 0.08) : 0.035),
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(Color.white.opacity(isEnabled ? 0.09 : 0.045), lineWidth: 1)
            )
            .scaleEffect(configuration.isPressed && isEnabled ? 0.96 : 1)
    }
}

private struct QuietButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .labelStyle(.titleAndIcon)
            .foregroundStyle(Color.white.opacity(configuration.isPressed ? 0.62 : 0.72))
            .padding(.horizontal, 8)
            .frame(height: 40)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
    }
}

private struct IconButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Color.white.opacity(configuration.isPressed ? 0.9 : 0.46))
            .frame(width: 40, height: 40)
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
    }
}
