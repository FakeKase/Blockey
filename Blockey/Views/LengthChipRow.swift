import SwiftUI

/// The length chips: the presets, then Custom. Extracted from the composer so the block sheet can
/// offer the same row (`docs/ui-spec-timeline-touch.md` 6.2): 30 to 90 minutes is one chip tap.
///
/// It owns the Custom picker, and nothing else about the host. The composer passes a binding that
/// calls `draft.select(minutes:)` (so a one-off extra length goes away when a preset is chosen) and
/// `onCustomChosen` for the picker's Done (the New block sheet routes that through its fit clamp,
/// and the draft records the length as the one-off extra). Architect addendum R0.10.
struct LengthChipRow: View {
    @Binding var minutes: Int
    /// Chips above this are disabled, not hidden. Nil means no limit (the inbox). In the composer
    /// this is the free time; in the block sheet it is the room to midnight, never the free time,
    /// because a manual edit may overlap a meeting.
    var maxMinutes: Int?
    /// Spoken on a disabled chip.
    var disabledHint: String
    /// Taller chips for the sheets (44). Nil-never-0 below: see `chip`.
    var minHeight: CGFloat = 0
    /// VoiceOver reads the row as one group with this label, when the host draws no heading of its own.
    var groupLabel: String?
    /// The picker's Done. Nil writes `minutes` directly.
    var onCustomChosen: ((Int) -> Void)?

    @State private var isChoosingLength = false

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Spacing.xs) {
                ForEach(ComposerDraft.presetDurations, id: \.self) { preset in
                    let fits = maxMinutes.map { preset <= $0 } ?? true
                    chip(label: SuggestionChipText.duration(preset),
                         selected: minutes == preset,
                         isDisabled: !fits) { minutes = preset }
                }
                customChip
            }
            .padding(.horizontal, 1)
        }
        .modifier(GroupLabel(label: groupLabel))
        .sheet(isPresented: $isChoosingLength) {
            CustomLengthPicker(current: minutes, availableMinutes: maxMinutes) { chosen in
                if let onCustomChosen { onCustomChosen(chosen) } else { minutes = chosen }
            }
        }
    }

    private var customChip: some View {
        let custom = ComposerDraft.customLength(minutes)
        // Nothing fits (under 5 minutes): off, like a preset that is too long.
        let hasRoom = !CustomLength.options(availableMinutes: maxMinutes).isEmpty
        return chip(label: custom.map(CustomLength.label) ?? "Custom",
                    selected: custom != nil,
                    isDisabled: !hasRoom,
                    spokenLabel: custom.map { "Custom length, \(SpokenDuration.text(minutes: $0))" } ?? "Custom length",
                    hint: "Opens the length picker") { isChoosingLength = true }
    }

    /// The selected chip is ringed in ink with a check mark, so selection is never colour alone;
    /// the rest sit on `controlFill`. The capsule stays about as tall as before, the tap area
    /// grows to `minHeight`.
    private func chip(label: String, selected: Bool,
                      isDisabled: Bool = false, spokenLabel: String? = nil, hint: String? = nil,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: Spacing.xxs) {
                if selected { Image(systemName: "checkmark").font(.caption2.weight(.bold)).accessibilityHidden(true) }
                Text(label)
            }
                .typeRole(.label)
                .foregroundStyle(ColorRole.inkPrimary.color)
                .padding(.horizontal, Spacing.sm)
                .padding(.vertical, Spacing.xs)
                .background(ColorRole.controlFill.color, in: Capsule())
                .overlay(Capsule().strokeBorder(selected ? ColorRole.inkPrimary.color : .clear, lineWidth: Stroke.selection))
                // Nil, never 0: `.frame(minHeight: 0)` makes the chip's height flexible down to
                // nothing, and inside a horizontal ScrollView under the inbox's greedy List the
                // whole Length row collapsed to zero height (the heading showed, the chips did not).
                .frame(minHeight: minHeight > 0 ? minHeight : nil)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        // Same 30 percent as the disabled primary button (design-tokens 4.4).
        .opacity(isDisabled ? 0.3 : 1)
        .accessibilityHint(isDisabled ? disabledHint : (hint ?? ""))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .modifier(OptionalSpokenLabel(label: spokenLabel))
    }

    /// A spoken label only where the drawn one would be read badly (`3h 10m`).
    private struct OptionalSpokenLabel: ViewModifier {
        let label: String?
        func body(content: Content) -> some View {
            if let label { content.accessibilityLabel(label) } else { content }
        }
    }

    private struct GroupLabel: ViewModifier {
        let label: String?
        func body(content: Content) -> some View {
            if let label {
                content.accessibilityElement(children: .contain).accessibilityLabel(label)
            } else {
                content
            }
        }
    }
}
