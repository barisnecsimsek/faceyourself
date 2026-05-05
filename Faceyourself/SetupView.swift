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
    private let warning = Color(red: 1.0, green: 0.68, blue: 0.22)
    private let danger = Color(red: 1.0, green: 0.28, blue: 0.24)

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    header
                    verificationCallout
                    setupGuideSection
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
        settingsSection(
            "Required Checks",
            subtitle: "Faceyourself needs both verified before it can work automatically."
        ) {
            permissionRow(
                title: "Camera",
                description: "Required to show the mirror preview.",
                statusText: cameraVerificationText,
                statusTint: cameraStatusTint,
                isVerified: isCameraVerified,
                buttonTitle: "Verify Camera",
                buttonSystemImage: "video.badge.plus",
                actionTint: cameraActionTint
            ) {
                model.actions.requestCameraAccess()
            }

            rowDivider

            permissionRow(
                title: "Browser Automation",
                description: "Required to detect when you are on a configured social site.",
                statusText: automationVerificationText,
                statusTint: automationStatusTint,
                isVerified: isAutomationVerified,
                buttonTitle: "Verify Browser",
                buttonSystemImage: "arrow.clockwise",
                actionTint: warning,
                secondaryButtonTitle: "Privacy Settings",
                secondaryButtonSystemImage: "gearshape"
            ) {
                model.actions.checkAutomation()
            } secondaryAction: {
                model.actions.openAutomationSettings()
            }
        }
    }

    private var appSection: some View {
        settingsSection("App") {
            timerRow

            rowDivider

            updatesRow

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

    private var updatesRow: some View {
        HStack(alignment: .center, spacing: 18) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Updates")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(textPrimary)

                Text("Check GitHub Releases for the latest notarized DMG.")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(textSecondary)
            }

            Spacer(minLength: 18)

            Button {
                model.actions.checkForUpdates()
            } label: {
                Label("Check", systemImage: "arrow.down.circle")
            }
            .buttonStyle(SecondaryButtonStyle())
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

    private var verificationCallout: some View {
        let tint = hasCompletedRequiredChecks ? accent : warning

        return HStack(alignment: .center, spacing: 14) {
            Image(systemName: hasCompletedRequiredChecks ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 38, height: 38)
                .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text(hasCompletedRequiredChecks ? "Setup verified" : "Finish required setup")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(textPrimary)

                Text(verificationCalloutMessage)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(textSecondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 16)

            Text("\(verifiedChecksCount)/2 verified")
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(tint)
                .textCase(.uppercase)
                .padding(.horizontal, 10)
                .frame(height: 28)
                .background(tint.opacity(0.13), in: Capsule())
        }
        .padding(14)
        .background(tint.opacity(0.09), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(tint.opacity(0.24), lineWidth: 1)
        }
    }

    private var setupGuideSection: some View {
        settingsSection(
            "First-Run Checklist",
            subtitle: "Complete these once, then Faceyourself runs quietly."
        ) {
            setupStepRow(
                number: 1,
                title: "Allow camera access",
                subtitle: "Faceyourself needs camera permission to show the mirror.",
                isComplete: isCameraVerified,
                buttonTitle: "Verify Camera",
                buttonSystemImage: "video.badge.plus"
            ) {
                model.actions.requestCameraAccess()
            }

            rowDivider

            setupStepRow(
                number: 2,
                title: "Allow browser automation",
                subtitle: "Open a supported browser, then let Faceyourself read the active tab URL.",
                isComplete: isAutomationVerified,
                buttonTitle: "Verify Browser",
                buttonSystemImage: "arrow.clockwise"
            ) {
                model.actions.checkAutomation()
            }

            rowDivider

            setupStepRow(
                number: 3,
                title: "Test on a social site",
                subtitle: "Open x.com in your default browser. The mirror should appear when detection matches.",
                isComplete: model.isOverlayVisible,
                buttonTitle: "Open Test Site",
                buttonSystemImage: "safari"
            ) {
                model.actions.openSocialTestSite()
            }
        }
    }

    private func settingsSection<Content: View>(
        _ title: String,
        subtitle: String? = nil,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader(title: title, subtitle: subtitle)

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

    private func permissionRow(
        title: String,
        description: String,
        statusText: String,
        statusTint: Color,
        isVerified: Bool,
        buttonTitle: String,
        buttonSystemImage: String,
        actionTint: Color,
        secondaryButtonTitle: String? = nil,
        secondaryButtonSystemImage: String? = nil,
        action: @escaping () -> Void,
        secondaryAction: (() -> Void)? = nil
    ) -> some View {
        HStack(alignment: .center, spacing: 18) {
            VStack(alignment: .leading, spacing: 7) {
                Text(title)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(textPrimary)

                Text(description)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(textSecondary)

                statusBadge(text: statusText, tint: statusTint)
            }

            Spacer(minLength: 18)

            if isVerified {
                verifiedBadge
            } else {
                HStack(spacing: 8) {
                    if let secondaryButtonTitle,
                       let secondaryButtonSystemImage,
                       let secondaryAction {
                        Button(action: secondaryAction) {
                            Label(secondaryButtonTitle, systemImage: secondaryButtonSystemImage)
                        }
                        .buttonStyle(SecondaryButtonStyle())
                    }

                    Button(action: action) {
                        Label(buttonTitle, systemImage: buttonSystemImage)
                    }
                    .buttonStyle(PrimaryButtonStyle(accent: actionTint))
                }
            }
        }
        .padding(.vertical, 14)
    }

    private func setupStepRow(
        number: Int,
        title: String,
        subtitle: String,
        isComplete: Bool,
        buttonTitle: String,
        buttonSystemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        HStack(alignment: .center, spacing: 14) {
            ZStack {
                if isComplete {
                    Circle()
                        .fill(accent)

                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white)
                } else {
                    Circle()
                        .fill(Color.white.opacity(0.08))

                    Text("\(number)")
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundStyle(textSecondary)
                }
            }
            .frame(width: 26, height: 26)

            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(textPrimary)

                Text(subtitle)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(textSecondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 18)

            if isComplete {
                verifiedBadge
            } else {
                Button(action: action) {
                    Label(buttonTitle, systemImage: buttonSystemImage)
                }
                .buttonStyle(SecondaryButtonStyle())
            }
        }
        .padding(.vertical, 14)
    }

    private func statusBadge(text: String, tint: Color) -> some View {
        HStack(spacing: 7) {
            Circle()
                .fill(tint)
                .frame(width: 7, height: 7)

            Text(text)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(textPrimary.opacity(0.84))
                .lineLimit(2)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(tint.opacity(0.12), in: Capsule())
    }

    private var verifiedBadge: some View {
        Label("Verified", systemImage: "checkmark.circle.fill")
            .font(.system(size: 13, weight: .medium))
            .labelStyle(.titleAndIcon)
            .foregroundStyle(accent)
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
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
            return danger
        case .notDetermined:
            return warning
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
            return warning
        }

        return textTertiary
    }

    private var isCameraVerified: Bool {
        model.cameraPermissionStatus == .authorized
    }

    private var isAutomationVerified: Bool {
        model.automationMessage.lowercased().contains("can read")
    }

    private var hasCompletedRequiredChecks: Bool {
        isCameraVerified && isAutomationVerified
    }

    private var verifiedChecksCount: Int {
        [isCameraVerified, isAutomationVerified].filter { $0 }.count
    }

    private var verificationCalloutMessage: String {
        if hasCompletedRequiredChecks {
            return "Camera and browser automation are verified. Faceyourself is ready to detect social browsing."
        }

        return "Verify the two checks below. Camera shows the mirror; browser automation tells Faceyourself when to appear."
    }

    private var cameraVerificationText: String {
        isCameraVerified ? "Verified: camera access is allowed" : "Needs verification: \(model.cameraPermissionStatus.label)"
    }

    private var automationVerificationText: String {
        isAutomationVerified ? "Verified: \(model.automationMessage)" : "Needs verification: \(model.automationMessage)"
    }

    private var cameraActionTint: Color {
        switch model.cameraPermissionStatus {
        case .denied, .restricted:
            return danger
        default:
            return warning
        }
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
