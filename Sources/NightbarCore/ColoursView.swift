import SwiftUI

/// The two colour settings shown together so either appearance can be edited without switching to it.
struct ColoursView: View {
    let model: MenuBarColoursModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Keep the notice's space when enabled so toggling Nightbar cannot clip the controls.
            if model.isEnabled {
                disabledNotice.hidden()
            } else {
                disabledNotice
            }
            ForEach(MenuBarColourVariant.allCases, id: \.self) { variant in
                ColourSection(model: model, variant: variant)
            }
        }
        .padding(20)
        .frame(width: 350)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var disabledNotice: some View {
        Label("Colours take effect when Nightbar is turned on.", systemImage: "info.circle")
            .font(.callout)
            .foregroundStyle(.secondary)
    }
}

/// The controls and active badge for one menu bar appearance.
private struct ColourSection: View {
    let model: MenuBarColoursModel
    let variant: MenuBarColourVariant

    private var isAutomatic: Bool {
        model.colours(for: variant).text == nil
    }

    var body: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                picker("Background Colour", colour: \.background, set: model.setBackground)
                Toggle(
                    "Automatic Text Colour",
                    isOn: Binding(get: { isAutomatic }, set: { model.setAutomaticText($0, for: variant) })
                )
                picker("Text Colour", colour: \.effectiveText, set: model.setText)
                    .disabled(isAutomatic)
                Button("Reset to Black") { model.reset(variant) }
                    .disabled(model.colours(for: variant) == .standard)
            }
            .padding(.top, 4)
        } label: {
            HStack(spacing: 8) {
                Text(variant.isDark ? "Dark Menu Bar" : "Light Menu Bar")
                    .font(.headline)
                if model.activeVariant == variant {
                    Text(model.isEnabled ? "In use" : "Current")
                        .font(.caption)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(.tint.opacity(0.15), in: Capsule())
                }
            }
        }
    }

    private func picker(
        _ title: LocalizedStringKey,
        colour: KeyPath<MenuBarColours, RGBColour>,
        set: @escaping (RGBColour, MenuBarColourVariant) -> Void
    ) -> some View {
        ColorPicker(
            title,
            selection: Binding(
                get: { Color(nsColor: model.colours(for: variant)[keyPath: colour].sRGBColor) },
                set: { if let colour = RGBColour(sRGB: NSColor($0)) { set(colour, variant) } }
            ),
            supportsOpacity: false
        )
    }
}
