import SwiftUI
import SwiftData

/// Where both composers get their suggestions from, so the inbox and the New block sheet
/// suggest from the same history (Today-first spec 1.4).
@MainActor
enum ComposerSources {

    /// The ranked row plus the raw calendar history, which the New block sheet also reads for its
    /// "Same as last" chip.
    static func load(context: ModelContext, calendars: CalendarService,
                     query: String) -> (row: ComposerSuggestionRow, history: [TitleSample]) {
        let rows = (try? context.fetch(FetchDescriptor<TemplateRow>())) ?? []
        let templates = rows.map {
            TitleSample(title: $0.title, minutes: $0.durationMinutes, categorySlug: $0.categoryRaw, date: nil)
        }
        let history = calendars.blockHistory(endingAt: .now)
        // Any slug the history or a template carries is offered: the catalog can draw all of
        // them, a stand-in or archived one included (UI spec 1.4).
        let slugs = Set((history + templates).compactMap(\.categorySlug))
        var row = ComposerSuggestionRow(history: history, templates: templates, knownSlugs: slugs)
        row.refresh(query: query, now: .now)
        return (row, history)
    }
}

/// The composer's fields: title, suggestion chips, length chips, category rows and the New
/// category chip. Shared by the inbox tray and the New block sheet (Today-first spec 1.4), which
/// differ only in what submitting does, and in the sheet passing an `availableMinutes` limit.
///
/// The host owns the draft and the suggestion row, because it decides when they are loaded and
/// cleared, and what a submit means.
struct BlockComposerFields: View {
    @Binding var draft: ComposerDraft
    @Binding var suggestions: ComposerSuggestionRow
    var titleFocus: FocusState<Bool>.Binding

    let placeholder: String
    /// The Return key, and the inline arrow when `submitButtonLabel` is set.
    var onSubmit: () -> Void
    /// The inbox keeps its inline "Add to inbox" arrow. The sheet has a pinned button instead.
    var submitButtonLabel: String?
    /// The short armed detent has no room for the chips.
    var isCompact = false
    /// Free minutes at the chosen start. A length chip longer than this is disabled, not hidden.
    /// Nil means no limit (the inbox).
    var availableMinutes: Int?
    /// Taller length chips for the sheet (44 pt). The inbox keeps its row height.
    var lengthChipMinHeight: CGFloat = 0
    /// "Same as last", already filtered to categories that can still be used. Nil hides the chip.
    var lastUsed: LastUsedBlock.Choice?
    /// Called after a suggestion has filled the draft. The sheet clamps the length here.
    var onSuggestionApplied: (TitleSuggestion) -> Void = { _ in }
    /// The "Same as last" chip. The host applies it, because it must respect the fit clamp.
    var onLastUsedApplied: (LastUsedBlock.Choice) -> Void = { _ in }

    @Environment(\.categoryCatalog) private var catalog
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var isChoosingCategory = false
    @State private var adoption: AdoptionOutcome?
    @State private var newCategory: CategoryEditorRequest?

    private var draftTitle: Binding<String> {
        Binding(get: { draft.title }, set: { draft.title = $0 })
    }

    var body: some View {
        VStack(spacing: 10) {
            titleRow
            suggestionChips
            durationAndCategoryRows
        }
        .sheet(isPresented: $isChoosingCategory) {
            NavigationStack {
                CategoryChoiceList(current: draft.category, onSelect: { draft.category = $0 },
                                   showsCancel: true, outcome: $adoption)
            }
        }
        // The New chip. The new category becomes the draft's, and the row scrolls to it.
        .sheet(item: $newCategory) { request in
            CategoryEditorSheet(mode: request.mode, catalog: catalog) { draft.category = $0.slug }
        }
        #if DEBUG && targetEnvironment(simulator)
        .task { if DemoScenario.wantsComposerNew { newCategory = CategoryEditorRequest(mode: .add) } }
        #endif
    }

    // MARK: Title

    private var titleRow: some View {
        HStack(spacing: Spacing.xs) {
            TextField(placeholder, text: draftTitle)
                .textFieldStyle(.plain)
                .typeRole(.rowTitle)
                .focused(titleFocus)
                .submitLabel(.done)
                .onSubmit(onSubmit)
                // The cap only bites on paste or a very long entry, and trims by Character so it
                // never cuts a Thai cluster. A field already past 200 is rewritten once; below
                // that, typing never touches the text, so IME composition is left alone.
                .onChange(of: draft.title) { _, new in
                    if new.count > ComposerTitle.maxLength {
                        draft.title = String(new.prefix(ComposerTitle.maxLength))
                    }
                }
                // Debounce-only: `.task(id:)` cancels the sleep on every keystroke, so chips
                // update about 250 ms after typing stops. SwiftUI's TextField does not expose
                // marked text, so chips can update mid-composition if a pause is long enough.
                .task(id: draft.title) {
                    try? await _Concurrency.Task.sleep(for: ComposerSuggestionRow.debounce)
                    guard !_Concurrency.Task.isCancelled else { return }
                    suggestions.refresh(query: draft.title, now: .now)
                }

            if let submitButtonLabel {
                Button(action: onSubmit) {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.title2)
                        .frame(minWidth: Spacing.minTap, minHeight: Spacing.minTap)
                        .contentShape(Rectangle())
                }
                .disabled(ComposerTitle.forSubmit(draft.title).isEmpty)
                .accessibilityLabel(submitButtonLabel)
            }
        }
        .padding(.horizontal, Spacing.sm)
        .padding(.vertical, Spacing.xs)
        .frame(minHeight: Spacing.minTap)
        .background(ColorRole.controlFill.color, in: RoundedRectangle(cornerRadius: Radius.card))
    }

    // MARK: Length and category

    /// Where the row last scrolled to. The key changes when the selection or the number of chips
    /// does, so a category created from `New` is scrolled into view once it exists.
    private struct ScrollKey: Hashable {
        var category: String
        var count: Int
    }

    private static let newChipID = "new-category"

    /// Duration chips and category chips (UI spec 1.4). Expanded: one horizontal row that scrolls
    /// to the selected or new chip. Collapsed (more than eight, or an accessibility size): the
    /// duration row, then the category chip on a line of its own so its chevron is never clipped.
    @ViewBuilder
    private var durationAndCategoryRows: some View {
        let layout = CategoryChoiceLayout(catalog: catalog, current: draft.category)
        if ComposerCategoryRow.isCollapsed(unarchivedCount: layout.rows.count,
                                           isAccessibilitySize: typeSize.isAccessibilitySize) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) { durationChips }
                    .padding(.horizontal, 1)
            }
            collapsedCategoryLine(layout)
        } else {
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        durationChips
                        Divider().frame(height: 18).padding(.horizontal, 2)
                        // One labelled group, so VoiceOver announces "Category" once and each chip
                        // is read as an option inside it.
                        HStack(spacing: 6) {
                            ForEach(layout.chipOrder, id: \.slug) { category in
                                categoryChip(category, selected: category.slug == layout.selectedSlug)
                                    .id(category.slug ?? "")
                            }
                            newChip.id(Self.newChipID)
                        }
                        .accessibilityElement(children: .contain)
                        .accessibilityLabel("Category")
                    }
                    .padding(.horizontal, 1)
                }
                .task(id: ScrollKey(category: draft.category, count: layout.chipOrder.count)) {
                    // Nil anchor: the least scrolling that brings the chip into view, so the
                    // duration chips stay visible when the selected chip is already on screen.
                    withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) {
                        // The last chip is selected (a category just created, say): bring the New chip
                        // into view with it, so the end of the row is never half cut off.
                        if let last = layout.chipOrder.last, last.slug == layout.selectedSlug {
                            proxy.scrollTo(Self.newChipID, anchor: .trailing)
                        } else {
                            proxy.scrollTo(layout.selectedSlug ?? CategoryCatalog.fallbackSlug)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var durationChips: some View {
        ForEach(draft.durations, id: \.self) { minutes in
            let fits = availableMinutes.map { minutes <= $0 } ?? true
            chip(label: SuggestionChipText.duration(minutes),
                 selected: draft.minutes == minutes,
                 isDisabled: !fits) { draft.select(minutes: minutes) }
        }
    }

    /// The collapsed chip on its own line, fully visible: it is not inside the horizontal scroll
    /// view, which clipped its trailing chevron.
    private func collapsedCategoryLine(_ layout: CategoryChoiceLayout) -> some View {
        let current = catalog.resolve(draft.category)
        let stacked = typeSize.isAccessibilitySize
        let wrap = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                           : AnyLayout(HStackLayout(spacing: 6))
        return wrap {
            Button { isChoosingCategory = true } label: {
                HStack(spacing: 4) {
                    CategoryGlyph(style: CategoryStyle(current), size: .caption)
                    Text(current.name)
                        .lineLimit(stacked ? 3 : 1)
                        .truncationMode(.tail)
                        .multilineTextAlignment(.leading)
                    Image(systemName: "chevron.up.chevron.down").font(.caption2).accessibilityHidden(true)
                }
                .font(.footnote.weight(.medium))
                .foregroundStyle(.primary)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 18))
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Category, \(current.name)")
            .accessibilityHint("Opens the list of categories")
            newChip
            if !stacked { Spacer(minLength: 0) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// `New` opens the category editor (spec 1.4).
    private var newChip: some View {
        Button { newCategory = CategoryEditorRequest(mode: .add) } label: {
            Label("New", systemImage: "plus")
                .labelStyle(.titleAndIcon)
                .font(.footnote.weight(.medium))
                .foregroundStyle(.primary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Capsule().strokeBorder(Color.accentColor.opacity(0.45), lineWidth: 1))
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("New category")
        .accessibilityHint("Opens the category editor")
    }

    /// Today's paint (tint at the existing opacities, now from the category's spine) with the
    /// text kept `.primary` and a check mark on the selected chip, so selection is never colour
    /// alone. The capsule stays about as tall as before; the tap area grows to 44 pt.
    private func categoryChip(_ category: ResolvedCategory, selected: Bool) -> some View {
        let style = CategoryStyle(category)
        let tint = style.spine
        return Button {
            if let slug = category.slug { draft.category = slug }
        } label: {
            HStack(spacing: 4) {
                if selected { Image(systemName: "checkmark").font(.caption2.weight(.bold)).accessibilityHidden(true) }
                CategoryGlyph(style: style, size: .caption)
                Text(category.name).lineLimit(1).truncationMode(.tail)
            }
            .font(.footnote.weight(.medium))
            .foregroundStyle(.primary)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(selected ? tint.opacity(0.2) : Color.primary.opacity(0.05), in: Capsule())
            .overlay(Capsule().strokeBorder(selected ? tint.opacity(0.6) : .clear, lineWidth: 1))
            .frame(maxWidth: 180, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(CategoryPickerCopy.listAccessibilityLabel(for: category))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    // MARK: Suggestions

    /// Nothing at all (no placeholder, no reserved height) when there is nothing to suggest, and
    /// hidden at the short armed detent, where 54 pt more would push the task list off screen.
    ///
    /// "Same as last" leads the row when there is a last-used choice. It does not depend on the
    /// title, so it shows on an empty field too: it sets category and length, never the title.
    @ViewBuilder
    private var suggestionChips: some View {
        let chips = isCompact ? [] : suggestions.visibleChips(for: draft.title)
        let offered = isCompact ? nil : lastUsed.flatMap {
            LastUsedBlock.isShown($0, topSuggestion: chips.first) ? $0 : nil
        }
        Group {
            if !chips.isEmpty || offered != nil {
                if typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 6) {
                        if let offered { lastUsedChip(offered) }
                        ForEach(chips, id: \.self) { suggestionChip($0) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .transition(.opacity)
                } else {
                    // Same idiom as the duration row below: chips keep their natural width and
                    // scroll sideways rather than squeezing three titles into one line.
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            if let offered { lastUsedChip(offered) }
                            ForEach(chips, id: \.self) { suggestionChip($0) }
                        }
                        .padding(1)
                    }
                    .transition(.opacity)
                }
            }
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: chips)
    }

    private func suggestionChip(_ suggestion: TitleSuggestion) -> some View {
        Button { apply(suggestion) } label: {
            HStack(spacing: 4) {
                if let slug = suggestion.categorySlug {
                    CategoryGlyph(style: catalog.style(slug), size: .caption)
                }
                Text(SuggestionChipText.visible(suggestion))
                    .font(.caption.weight(.medium))
                    .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                    .truncationMode(.middle)
                    .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : 200, alignment: .leading)
            }
            .padding(.horizontal, 10)
            .frame(minHeight: 44)
            .background(Capsule().strokeBorder(Color.accentColor.opacity(0.45), lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(SuggestionChipText.accessibilityLabel(
            suggestion, categoryName: suggestion.categorySlug.map { catalog.resolve($0).name }))
        .accessibilityHint("Suggestion. Fills the title, duration and category")
    }

    /// The same outline as a title suggestion, so it reads as one of them. A check mark shows
    /// when the draft already matches, so tapping it is never a silent no-op.
    private func lastUsedChip(_ choice: LastUsedBlock.Choice) -> some View {
        let name = catalog.resolve(choice.categorySlug).name
        let text = PlanCopy.sameAsLast(categoryName: name, minutes: choice.minutes)
        let matches = draft.category == choice.categorySlug && draft.minutes == choice.minutes
        return Button { onLastUsedApplied(choice) } label: {
            HStack(spacing: 4) {
                if matches { Image(systemName: "checkmark").font(.caption2.weight(.bold)).accessibilityHidden(true) }
                CategoryGlyph(style: catalog.style(choice.categorySlug), size: .caption)
                Text(text)
                    .font(.caption.weight(.medium))
                    .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                    .truncationMode(.middle)
                    .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : 240, alignment: .leading)
            }
            .padding(.horizontal, 10)
            .frame(minHeight: 44)
            .background(Capsule().strokeBorder(Color.accentColor.opacity(0.45), lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(SpokenDuration.sameAsLast(categoryName: name, minutes: choice.minutes))
        .accessibilityHint("Suggestion. Sets the category and duration, not the title")
        .accessibilityAddTraits(matches ? [.isButton, .isSelected] : .isButton)
    }

    private func apply(_ suggestion: TitleSuggestion) {
        draft.apply(suggestion)
        suggestions.suppress(forText: draft.title)
        titleFocus.wrappedValue = true
        onSuggestionApplied(suggestion)
    }

    private func chip(label: String, tint: Color = .accentColor, selected: Bool,
                      isDisabled: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.caption.weight(.medium))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(selected ? tint.opacity(0.2) : Color.primary.opacity(0.05),
                            in: Capsule())
                .overlay(Capsule().strokeBorder(selected ? tint.opacity(0.6) : .clear, lineWidth: 1))
                .foregroundStyle(selected ? tint : Color.primary)
                .frame(minHeight: lengthChipMinHeight)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        // Same 30 percent as the disabled primary button (design-tokens 4.4).
        .opacity(isDisabled ? 0.3 : 1)
        .accessibilityHint(isDisabled ? "Not enough free time" : "")
    }
}
