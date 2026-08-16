import SwiftUI

/// The paywall. Shown at the bottom of the panel until the unlock is bought.
///
/// Kept deliberately quiet: neutral card, no coloured border, colour used only
/// on the three feature glyphs and the single call to action. One focal point.
struct UpgradeCard: View {

    @ObservedObject var store: Store
    let accent: Color
    let isShiba: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(isShiba
                 ? String(localized: "pro.shibaTitle", defaultValue: "Enjoy more with your Shiba")
                 : String(localized: "pro.title", defaultValue: "Unlock everything"))
                .font(.system(size: 12, weight: .semibold))

            VStack(alignment: .leading, spacing: 5) {
                bullet("arrow.up.left.and.arrow.down.right", Text("pro.companionSizes", comment: "Companion sizes"))
                if isShiba {
                    bullet("pawprint.fill", Text("pro.pawEffects", comment: "Paw click effects"))
                } else {
                    bullet("hand.tap.fill", Text("menu.ripple", comment: "Click ripple"))
                }
                bullet("eye.fill", Text("pro.displayModes", comment: "Display modes"))
                bullet("paintpalette.fill", Text("pro.colorsAndSpotlight", comment: "Colours and spotlight"))
                bullet("power", Text("pro.launchAtLogin", comment: "Start at login"))
            }

            Text("pro.oneTime", comment: "One-time purchase, no subscription")
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)

            VStack(spacing: 4) {
                Button {
                    Task { await store.purchase() }
                } label: {
                    Text(buyLabel)
                        .font(.system(size: 12, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.borderedProminent)
                .disabled(store.isWorking)

                Button {
                    Task { await store.restore() }
                } label: {
                    Text("pro.restore", comment: "Restore purchases")
                        .font(.system(size: 10))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .disabled(store.isWorking)
            }
            .padding(.top, 1)

            if let message = store.errorMessage {
                Text(message)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Color.primary.opacity(0.055))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .animation(.easeInOut(duration: 0.2), value: store.errorMessage)
    }

    private func bullet(_ symbol: String, _ label: Text) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 10))
                .foregroundStyle(accent)
                .frame(width: 13, alignment: .center)
            label
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
    }

    private var buyLabel: String {
        if let price = store.displayPrice {
            return String(localized: "pro.buyWithPrice",
                          defaultValue: "Unlock — \(price)")
        }
        return String(localized: "pro.buy", defaultValue: "Unlock everything")
    }
}

/// Small padlock shown next to a control the free version cannot use.
struct LockBadge: View {
    var body: some View {
        Image(systemName: "lock.fill")
            .font(.system(size: 9, weight: .semibold))
            .foregroundStyle(.tertiary)
            .accessibilityLabel(Text("pro.lockedAccessibility",
                                     comment: "Accessibility label for locked controls"))
    }
}
