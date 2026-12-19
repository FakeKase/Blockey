import SwiftUI

/// The optional row between the title and Category (owner decision Q3): "Same as last" and the
/// title suggestions. It draws nothing, and reserves no height, when there is nothing to offer,
/// so a person with no history sees exactly the page without it. Removable: delete this file and
/// the `suggestions` property and the three `suggestion` bits in `NewBlockSheet`.
///
/// The chips look like the composer's (`BlockComposerFields`, whose own are private to it and
/// left alone because the inbox shares that file), but this row is built here, not extracted.
struct NewBlockSuggestionRow: View {
    let row: ComposerSuggestionRow
    let title: String
    let lastUsed: LastUsedBlock.Choice?
    let currentCategory: String
    let currentMinutes: Int
    var onSuggestion: (TitleSuggestion) -> Void
    var onLastUsed: (LastUsedBlock.Choice) -> Void

    @Environment(\.categoryCatalog) private var catalog
    @Environment(\.dynamicTypeSize) private var typeSize

    /// The most recent block whose category can still be used for new work: a stand-in or an
    /// archived category is skipped, not offered.
    static func usableLastUsed(in history: [TitleSample], catalog: CategoryCatalog) -> LastUsedBlock.Choice? {
        history.lazy
            .filter { sample in
                guard let slug = sample.categorySlug else { return false }
                let resolved = catalog.resolve(slug)
                return resolved.origin != .standIn && !resolved.isArchived
            }
            .compactMap { LastUsedBlock.choice(in: [$0]) }
            .first
    }

    var body: some View {
        let chips = row.visibleChips(for: title)
        let offered = lastUsed.flatMap { LastUsedBlock.isShown($0, topSuggestion: chips.first) ? $0 : nil }
        if !chips.isEmpty || offered != nil {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Spacing.xs) { content(chips, offered) }
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: Spacing.xs) { content(chips, offered) }.padding(1)
                }
            }
        }
    }

    @ViewBuilder
    private func content(_ chips: [TitleSuggestion], _ offered: LastUsedBlock.Choice?) -> some View {
        if let offered { lastUsedChip(offered) }
        ForEach(chips, id: \.self) { suggestionChip($0) }
    }

    private func chip(label: String, slug: String?, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: Spacing.xxs) {
                if selected { Image(systemName: "checkmark").font(.caption2.weight(.bold)).accessibilityHidden(true) }
                if let slug { CategoryGlyph(style: catalog.style(slug), size: .footnote, tinted: false) }
                Text(label)
                    .typeRole(.label)
                    .foregroundStyle(ColorRole.inkPrimary.color)
                    .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                    .truncationMode(.middle)
                    .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : 240, alignment: .leading)
            }
            .padding(.horizontal, Spacing.sm)
            .frame(minHeight: Spacing.minTap)
            .background(Capsule().strokeBorder(ColorRole.inkTertiary.color, lineWidth: Stroke.hairline))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func suggestionChip(_ suggestion: TitleSuggestion) -> some View {
        chip(label: SuggestionChipText.visible(suggestion), slug: suggestion.categorySlug, selected: false) {
            onSuggestion(suggestion)
        }
        .accessibilityLabel(SuggestionChipText.accessibilityLabel(
            suggestion, categoryName: suggestion.categorySlug.map { catalog.resolve($0).name }))
        .accessibilityHint("Suggestion. Fills the title, length and category")
    }

    private func lastUsedChip(_ choice: LastUsedBlock.Choice) -> some View {
        let name = catalog.resolve(choice.categorySlug).name
        let matches = currentCategory == choice.categorySlug && currentMinutes == choice.minutes
        return chip(label: PlanCopy.sameAsLast(categoryName: name, minutes: choice.minutes),
                    slug: choice.categorySlug, selected: matches) { onLastUsed(choice) }
            .accessibilityLabel(SpokenDuration.sameAsLast(categoryName: name, minutes: choice.minutes))
            .accessibilityHint("Suggestion. Sets the category and length, not the title")
            .accessibilityAddTraits(matches ? [.isButton, .isSelected] : .isButton)
    }
}
