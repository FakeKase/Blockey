import SwiftUI

/// The picker behind the composer's Custom chip: a wheel of lengths in 5-minute steps, from
/// 5 minutes up to the free time (the New block sheet) or 8 hours (the inbox). Cancel changes
/// nothing; Done hands the choice back and the host applies it, so the host's fit clamp still runs.
struct CustomLengthPicker: View {
    /// Free minutes at the start, or nil where there is no slot (the inbox).
    let availableMinutes: Int?
    let onDone: (Int) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var selection: Int

    init(current: Int, availableMinutes: Int?, onDone: @escaping (Int) -> Void) {
        self.availableMinutes = availableMinutes
        self.onDone = onDone
        // Opens on the current length, moved onto the grid and into the range, so the wheel
        // never starts on a value it does not offer.
        _selection = State(initialValue: CustomLength.snapped(current, availableMinutes: availableMinutes)
                           ?? CustomLength.minimum)
    }

    private var options: [Int] { CustomLength.options(availableMinutes: availableMinutes) }

    var body: some View {
        NavigationStack {
            // Scrolls so nothing clips at accessibility sizes, where the wheel rows grow.
            ScrollView {
                Picker("Length", selection: $selection) {
                    ForEach(options, id: \.self) { minutes in
                        Text(CustomLength.label(minutes))
                            .accessibilityLabel(SpokenDuration.text(minutes: minutes))
                            .tag(minutes)
                    }
                }
                .pickerStyle(.wheel)
                .labelsHidden()
                .padding(.horizontal, Spacing.pageMargin)
                // The wheel reads as "Length" plus the spoken value, not the compact "3h 10m".
                .accessibilityLabel("Length")
                .accessibilityValue(SpokenDuration.text(minutes: selection))
            }
            .navigationTitle("Length")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        // The free time can shrink while the wheel is open (a meeting arrives, the
                        // clock moves), leaving `selection` above the new top. Re-snap on the way out.
                        onDone(CustomLength.snapped(selection, availableMinutes: availableMinutes) ?? selection)
                        dismiss()
                    }
                    .disabled(options.isEmpty)
                }
            }
        }
        // A compact sheet is enough for the wheel; accessibility sizes get the full height.
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.height(320), .large])
        .presentationDragIndicator(.visible)
    }
}
