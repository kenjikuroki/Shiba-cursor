import AppKit
import SwiftUI

/// A drop-down that expands inline instead of opening an `NSMenu`.
///
/// `Picker(.menu)` and SwiftUI's `Menu` both hand off to AppKit, and AppKit
/// paints the highlighted row with the app's accent colour from the asset
/// catalog — which cannot be changed at runtime. Drawing the list ourselves is
/// the only way to make the selected row follow the colour the user picked.
struct TintedPicker<Option: Identifiable & Hashable>: View {

    let options: [Option]
    let title: (Option) -> String
    let accent: Color
    @Binding var selection: Option

    @State private var isExpanded = false
    @State private var hovered: Option.ID?

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            field
            if isExpanded {
                list
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .animation(.easeInOut(duration: 0.18), value: isExpanded)
    }

    // MARK: - Closed state

    private var field: some View {
        Button {
            isExpanded.toggle()
        } label: {
            HStack(spacing: 6) {
                Text(title(selection))
                    .font(.system(size: 12))
                Spacer(minLength: 4)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.primary.opacity(0.09))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Open state

    private var list: some View {
        VStack(spacing: 1) {
            ForEach(options) { option in
                Button {
                    selection = option
                    isExpanded = false
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 9, weight: .bold))
                            .opacity(option == selection ? 1 : 0)
                        Text(title(option))
                            .font(.system(size: 12))
                        Spacer(minLength: 4)
                    }
                    .foregroundStyle(option == selection ? onAccent : Color.primary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(background(for: option))
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .onHover { inside in
                    hovered = inside ? option.id : (hovered == option.id ? nil : hovered)
                }
            }
        }
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Color.primary.opacity(0.06))
        )
    }

    /// Black on yellow / white / green, white on red / blue.
    private var onAccent: Color {
        let ns = NSColor(accent).usingColorSpace(.sRGB) ?? .white
        let luminance = 0.2126 * ns.redComponent
            + 0.7152 * ns.greenComponent
            + 0.0722 * ns.blueComponent
        return luminance > 0.55 ? Color.black.opacity(0.85) : Color.white
    }

    private func background(for option: Option) -> Color {
        if option == selection {
            return accent.opacity(0.9)
        }
        if hovered == option.id {
            return Color.primary.opacity(0.10)
        }
        return .clear
    }
}
