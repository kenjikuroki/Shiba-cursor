import AppKit
import SwiftUI

struct MenuBarView: View {
    @EnvironmentObject private var settings: HaloSettings
    @ObservedObject private var store = Store.shared
    @StateObject private var tint = TintFader(HaloSettings.shared.effectiveColor.nsColor)
    @State private var launchAtLogin = LaunchAtLogin.isEnabled

    private var isPro: Bool { settings.isPro }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            Divider()
            appearanceRow
            if settings.cursorAppearance == .shiba {
                shibaSummary
            }
            sizeRow
            Divider()
            modeRow
            if settings.effectiveDisplayMode == .hold {
                holdKeyRow
            }
            if settings.effectiveDisplayMode == .toggle {
                shortcutRow
            }
            hint
            Divider()
            sectionLabel("menu.effectsSection", defaultValue: "Click & screen effects")
            featureToggles
            colorRow
            if settings.effectiveSpotlight {
                dimRow
            }
            if !isPro {
                UpgradeCard(store: store, accent: tint.color,
                            isShiba: settings.cursorAppearance == .shiba)
            }
            Divider()
            loginRow
            quitButton
        }
        .padding(14)
        .frame(width: 300)
        .tint(tint.color)
        .onAppear {
            launchAtLogin = LaunchAtLogin.isEnabled
            tint.fade(to: settings.effectiveColor.nsColor)
        }
        .onChange(of: settings.effectiveColor) { _, newValue in
            tint.fade(to: newValue.nsColor)
        }
    }

    // MARK: - Sections

    private var header: some View {
        Toggle(isOn: $settings.isEnabled) {
            Text(settings.cursorAppearance == .shiba
                 ? String(localized: "menu.enableShiba", defaultValue: "Shiba companion")
                 : String(localized: "menu.enable", defaultValue: "Highlight cursor"))
                .font(.system(size: 13, weight: .semibold))
        }
        .toggleStyle(.switch)
        .controlSize(.small)
    }

    private var featureToggles: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(isOn: Binding(
                get: { settings.effectiveClickRipple },
                set: { if isPro { settings.clickRipple = $0 } }
            )) {
                HStack(spacing: 5) {
                    Text(settings.cursorAppearance == .shiba
                         ? String(localized: "menu.pawRipple", defaultValue: "Paw print on click")
                         : String(localized: "menu.ripple", defaultValue: "Ripple on click"))
                    if !isPro { LockBadge() }
                }
            }
            .disabled(!isPro)

            Toggle(isOn: Binding(
                get: { settings.effectiveSpotlight },
                set: { if isPro { settings.spotlight = $0 } }
            )) {
                HStack(spacing: 5) {
                    Text("menu.spotlight", comment: "Dim everything but the cursor")
                    if !isPro { LockBadge() }
                }
            }
            .disabled(!isPro)
        }
        .toggleStyle(.switch)
        .controlSize(.small)
        .disabled(!settings.isEnabled)
    }

    private var colorRow: some View {
        row(label: Text(settings.cursorAppearance == .shiba
                        ? String(localized: "menu.effectColor", defaultValue: "Effect color")
                        : String(localized: "menu.color", defaultValue: "Color"))) {
            HStack(spacing: 8) {
                ForEach(HaloColor.allCases) { item in
                    let locked = !isPro && item != .yellow
                    Button {
                        settings.color = item
                    } label: {
                        Circle()
                            .fill(item.swiftUIColor)
                            .frame(width: 18, height: 18)
                            .opacity(locked ? 0.35 : 1)
                            .overlay(
                                Circle().strokeBorder(
                                    Color.primary.opacity(
                                        settings.effectiveColor == item ? 0.9 : 0.2
                                    ),
                                    lineWidth: settings.effectiveColor == item ? 2.5 : 1
                                )
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(locked)
                    .help(item.localizedName)
                    .accessibilityLabel(item.localizedName)
                }
            }
        }
    }

    private var appearanceRow: some View {
        row(label: Text("menu.companion", comment: "Cursor companion"), alignment: .top) {
            TintedPicker(
                options: CursorAppearance.allCases,
                title: { $0.localizedName },
                accent: tint.color,
                selection: $settings.cursorAppearance
            )
        }
    }

    private var sizeRow: some View {
        row(label: Text(settings.cursorAppearance == .shiba
                        ? String(localized: "menu.dogSize", defaultValue: "Dog size")
                        : String(localized: "menu.size", defaultValue: "Size"))) {
            HStack(spacing: 5) {
                Picker("", selection: Binding(
                    get: { settings.effectiveSize },
                    set: { if isPro { settings.size = $0 } }
                )) {
                    ForEach(HaloSize.allCases) { item in
                        Text(item.localizedName).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .disabled(!isPro)
                if !isPro { LockBadge() }
            }
        }
    }

    private var shibaSummary: some View {
        HStack(spacing: 7) {
            Image(systemName: "pawprint.fill")
                .font(.system(size: 11))
                .foregroundStyle(tint.color)
            Text("menu.shibaSummary", comment: "Short description of Shiba mode")
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
        }
        .padding(.leading, 86)
    }

    private func sectionLabel(_ key: LocalizedStringKey,
                              defaultValue: String) -> some View {
        Text(key)
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(.tertiary)
            .textCase(.uppercase)
            .accessibilityLabel(defaultValue)
    }

    private var dimRow: some View {
        row(label: Text("menu.dim", comment: "Spotlight dimming")) {
            Picker("", selection: $settings.spotlightDim) {
                ForEach(SpotlightDim.allCases) { item in
                    Text(item.localizedName).tag(item)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
    }

    @ViewBuilder
    private var modeRow: some View {
        if isPro {
            row(label: Text("menu.mode", comment: "Display mode"), alignment: .top) {
                TintedPicker(
                    options: DisplayMode.allCases,
                    title: { $0.localizedName },
                    accent: tint.color,
                    selection: $settings.displayMode
                )
            }
        } else {
            row(label: Text("menu.mode", comment: "Display mode")) {
                HStack(spacing: 5) {
                    Text(DisplayMode.hold.localizedName)
                        .font(.system(size: 12))
                    LockBadge()
                }
            }
        }
    }

    private var holdKeyRow: some View {
        row(label: Text("menu.holdKey", comment: "Key to hold down"), alignment: .top) {
            TintedPicker(
                options: HoldModifier.allCases,
                title: { $0.displayString },
                accent: tint.color,
                selection: $settings.holdModifier
            )
        }
    }

    private var shortcutRow: some View {
        row(label: Text("menu.shortcut", comment: "Keyboard shortcut"), alignment: .top) {
            TintedPicker(
                options: Shortcut.allCases,
                title: { $0.displayString },
                accent: tint.color,
                selection: $settings.shortcut
            )
        }
    }

    @ViewBuilder
    private var hint: some View {
        switch settings.effectiveDisplayMode {
        case .hold:
            hintText(String(
                localized: "hint.hold",
                defaultValue: "Hold \(settings.holdModifier.displayString) to show the spot."
            ))
        case .toggle:
            hintText(String(
                localized: "hint.toggle",
                defaultValue: "Press \(settings.shortcut.displayString) to show and hide."
            ))
        case .always:
            hintText(String(
                localized: "hint.always",
                defaultValue: "Press \(settings.shortcut.displayString) to turn the app off."
            ))
        }
    }

    private func hintText(_ string: String) -> some View {
        Text(string)
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var loginRow: some View {
        Toggle(isOn: Binding(
            get: { isPro && launchAtLogin },
            set: { newValue in
                guard isPro else { return }
                if LaunchAtLogin.set(newValue) {
                    launchAtLogin = newValue
                } else {
                    launchAtLogin = LaunchAtLogin.isEnabled
                }
            }
        )) {
            HStack(spacing: 5) {
                Text("menu.launchAtLogin", comment: "Start at login")
                if !isPro { LockBadge() }
            }
        }
        .toggleStyle(.switch)
        .controlSize(.small)
        .disabled(!isPro)
    }

    private var quitButton: some View {
        HStack {
            if isPro {
                Button {
                    Task { await store.restore() }
                } label: {
                    Text("pro.restore", comment: "Restore purchases")
                        .font(.system(size: 11))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                Text("menu.quit", comment: "Quit the app")
            }
            .controlSize(.small)
        }
    }

    // MARK: - Layout helper

    private func row<Content: View>(
        label: Text,
        alignment: VerticalAlignment = .center,
        @ViewBuilder content: () -> Content
    ) -> some View {
        HStack(alignment: alignment, spacing: 10) {
            label
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .frame(width: 76, alignment: .leading)
                .padding(.top, alignment == .top ? 4 : 0)
            content()
            Spacer(minLength: 0)
        }
    }
}
