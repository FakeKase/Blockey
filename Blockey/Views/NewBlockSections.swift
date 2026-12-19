import SwiftUI

/// The pieces of the New block page, each its own small view so the page body stays within what
/// the type checker will take (`docs/ui-spec-new-block.md` section 2).

// MARK: - Title

/// A bare field with a rule under it, no well (spec 2.2). The edit rules live in
/// `NewBlockDraft.titleAfterEdit`, so this only wires them: a typed Return arrives as a newline
/// (the field is vertical), is stripped, and closes the keyboard without adding.
struct NewBlockTitleField: View {
    @Binding var draft: NewBlockDraft
    var focus: FocusState<Bool>.Binding

    var body: some View {
        VStack(spacing: 0) {
            TextField("What are you working on?", text: text, axis: .vertical)
                .textFieldStyle(.plain)
                .typeRole(.rowTitle)
                .lineLimit(1...2)
                .focused(focus)
                .submitLabel(.done)
                // If Return submits instead of inserting a newline (unverified on a phone), it
                // still only closes the keyboard (owner decision Q4).
                .onSubmit { focus.wrappedValue = false }
                .frame(minHeight: Spacing.minTap, alignment: .leading)
            Rectangle()
                .fill((focus.wrappedValue ? ColorRole.inkPrimary : ColorRole.hairline).color)
                .frame(height: Stroke.hairline)
                .accessibilityHidden(true)
        }
    }

    /// Written through the draft only when the edit changed something, so IME composition and a
    /// trailing space are left alone.
    private var text: Binding<String> {
        Binding(
            get: { draft.title },
            set: { raw in
                let edit = NewBlockDraft.titleAfterEdit(raw)
                if edit.text != draft.title || edit.returnPressed { draft.apply(edit) }
                if edit.returnPressed { focus.wrappedValue = false }
            })
    }
}

// MARK: - Category

/// The category header and its wrapping swatch grid (spec 1.5, 2.4, 5.5).
struct NewBlockCategoryGrid: View {
    @Binding var category: String
    var onNewCategory: () -> Void

    @Environment(\.categoryCatalog) private var catalog
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .title3) private var scaledSide = Spacing.minTap

    private var side: CGFloat { max(Spacing.minTap, scaledSide) }
    private var cell: CGFloat { side + 2 * NewBlockMetrics.swatchRingGap }

    var body: some View {
        let layout = CategoryChoiceLayout(catalog: catalog, current: category)
        VStack(alignment: .leading, spacing: Spacing.xs) {
            header(name: catalog.resolve(category).name)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: cell), spacing: Spacing.xs, alignment: .center)],
                      alignment: .leading, spacing: Spacing.xs) {
                ForEach(layout.chipOrder, id: \.slug) { resolved in
                    swatch(resolved, selected: resolved.slug == layout.selectedSlug)
                }
                newSwatch
            }
            // One labelled group, as the chips were, so VoiceOver says "Category" once.
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Category")
        }
    }

    private func header(name: String) -> some View {
        // Stacked at accessibility sizes: side by side, "Category" broke mid-word at AX5.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xxs))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Spacing.xs))
        return layout {
            Text("Category")
                .typeRole(.label)
                .foregroundStyle(ColorRole.inkSecondary.color)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if !typeSize.isAccessibilitySize { Spacer(minLength: Spacing.xs) }
            // The chosen name is the selected swatch's spoken label already.
            Text(name)
                .typeRole(.label)
                .foregroundStyle(ColorRole.inkPrimary.color)
                .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                .truncationMode(.tail)
                .multilineTextAlignment(typeSize.isAccessibilitySize ? .leading : .trailing)
                .accessibilityHidden(true)
        }
    }

    private func swatch(_ resolved: ResolvedCategory, selected: Bool) -> some View {
        let style = CategoryStyle(resolved)
        return Button {
            if let slug = resolved.slug { category = slug }
        } label: {
            ZStack {
                Circle().fill(style.fill)
                Circle().strokeBorder(style.border, lineWidth: Stroke.hairline)
                CategoryGlyph(style: style, size: .title3, tinted: false)
                if selected {
                    Circle()
                        .strokeBorder(ColorRole.inkPrimary.color, lineWidth: Stroke.selection)
                        .frame(width: cell, height: cell)
                }
            }
            .frame(width: side, height: side)
            // The ring's room is always reserved, so selecting never moves anything.
            .frame(width: cell, height: cell)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(CategoryPickerCopy.listAccessibilityLabel(for: resolved))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    private var newSwatch: some View {
        Button(action: onNewCategory) {
            Image(systemName: "plus")
                .font(.body.weight(.medium))
                .foregroundStyle(ColorRole.inkPrimary.color)
                .frame(width: side, height: side)
                .background(Circle().strokeBorder(ColorRole.inkTertiary.color, lineWidth: Stroke.hairline))
                .frame(width: cell, height: cell)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("New category")
        .accessibilityHint("Opens the category editor")
    }
}

// MARK: - Rows

/// A collapsed Length or Starts row (spec 2.3, 5.2): label leading, value and chevron trailing.
/// One button. At accessibility sizes the label stacks above the value.
struct NewBlockPickerRow: View {
    let label: String
    let value: String
    let spokenValue: String
    let isOpen: Bool
    let collapsedHint: String
    let openHint: String
    var action: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xxs))
                             : AnyLayout(HStackLayout(spacing: Spacing.xs))
        Button(action: action) {
            layout {
                Text(label)
                    .typeRole(.rowTitle)
                    .foregroundStyle(ColorRole.inkPrimary.color)
                if !stacked { Spacer(minLength: Spacing.xs) }
                HStack(spacing: Spacing.xs) {
                    Text(value)
                        .typeRole(.rowTitle)
                        .foregroundStyle(ColorRole.inkPrimary.color)
                        .multilineTextAlignment(.trailing)
                    Image(systemName: isOpen ? "chevron.up" : "chevron.down")
                        .font(.footnote)
                        .foregroundStyle(ColorRole.inkSecondary.color)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)
            .frame(maxWidth: .infinity, minHeight: Spacing.minTap, alignment: .leading)
            .background(ColorRole.controlFill.color, in: RoundedRectangle(cornerRadius: Radius.card))
            .contentShape(RoundedRectangle(cornerRadius: Radius.card))
        }
        .buttonStyle(NewBlockRowButtonStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(spokenValue)
        .accessibilityHint(isOpen ? openHint : collapsedHint)
    }
}

/// Pressed state like `PrimaryButtonStyle`'s, without its capsule.
private struct NewBlockRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.8 : 1)
    }
}

// MARK: - Summary

/// The line under the rows (spec 1.6): where the free time ends, or the overlap in words with a
/// warning dot. The text stays `inkPrimary` on an overlap: the warning colour is not 4.5:1 on
/// every surface, so the dot carries the colour.
struct NewBlockSummaryLine: View {
    let state: NewBlockSummary.State
    let range: TimeRange
    let calendar: Calendar

    @Environment(\.locale) private var locale

    var body: some View {
        let text = NewBlockSummary.text(state, locale: locale, calendar: calendar, range: range)
        HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
            if case .overlapsFixed = state {
                Circle()
                    .fill(ColorRole.warning.color)
                    .frame(width: 8, height: 8)
                    .accessibilityHidden(true)
            }
            Text(text)
                // Before `typeRole`: the role sets its own ink, and the nearer style wins.
                .foregroundStyle(isOverlap ? ColorRole.inkPrimary.color : ColorRole.inkSecondary.color)
                .typeRole(.supporting)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var isOverlap: Bool {
        if case .overlapsFixed = state { return true }
        return false
    }
}
