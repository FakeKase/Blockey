import SwiftUI
import SwiftData

/// Templates, and which day of the week each one belongs to.
///
/// The weekday assignment is what turns the morning pass into a single tap:
/// Today already knows which template is yours, so the button says "Add my
/// Workday" rather than asking you to choose.
struct TemplatesView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \DayTemplate.name) private var templates: [DayTemplate]
    @Query private var assignments: [TemplateAssignment]

    @State private var newTemplateName = ""
    @State private var isAddingTemplate = false

    @Environment(\.dynamicTypeSize) private var typeSize
    private let weekdaySymbols = Calendar.current.weekdaySymbols

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(1...7, id: \.self) { weekday in
                        // Stacked at accessibility sizes: side by side, the day name lost the width
                        // contest and broke mid-word ("Wednes-day").
                        let wrap = typeSize.isAccessibilitySize
                            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xxs))
                            : AnyLayout(HStackLayout())
                        wrap {
                            Text(weekdaySymbols[weekday - 1])
                            if !typeSize.isAccessibilitySize { Spacer() }
                            Menu {
                                Button("None") { assign(nil, to: weekday) }
                                ForEach(templates) { template in
                                    Button(template.name) { assign(template.id, to: weekday) }
                                }
                            } label: {
                                Text(templateName(for: weekday) ?? "None")
                                    .typeRole(.control)
                                    .foregroundStyle(templateName(for: weekday) == nil
                                                     ? ColorRole.inkSecondary.color : ColorRole.inkPrimary.color)
                            }
                        }
                    }
                } header: {
                    Text("Your week").sectionHeader()
                }

                Section {
                    ForEach(templates) { template in
                        NavigationLink {
                            TemplateEditor(template: template)
                        } label: {
                            VStack(alignment: .leading, spacing: Spacing.xxs) {
                                Text(template.name)
                                Text(subtitle(for: template))
                                    .typeRole(.supporting)
                            }
                        }
                    }
                    .onDelete(perform: deleteTemplates)

                    Button {
                        isAddingTemplate = true
                    } label: {
                        Label("New template", systemImage: "plus")
                    }
                } header: {
                    Text("Templates").sectionHeader()
                } footer: {
                    if templates.contains(where: { $0.name == "Workday" || $0.name == "Weekend" }) {
                        Text("Workday and Weekend are examples. Edit them or make your own.").sectionFooter()
                    }
                }
            }
            .navigationTitle("Templates")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .alert("New template", isPresented: $isAddingTemplate) {
                TextField("Name", text: $newTemplateName)
                Button("Cancel", role: .cancel) { newTemplateName = "" }
                Button("Create") { createTemplate() }
            }
        }
    }

    private func subtitle(for template: DayTemplate) -> String {
        let count = template.rows.count
        let minutes = template.rows.reduce(0) { $0 + $1.durationMinutes }
        // The wording, and the `15h` and not `15.0h` rule, live in `TemplateCopy` where a test pins them.
        return TemplateCopy.subtitle(blockCount: count, totalMinutes: minutes)
    }

    private func templateName(for weekday: Int) -> String? {
        guard let id = assignments.first(where: { $0.weekday == weekday })?.templateID else { return nil }
        return templates.first { $0.id == id }?.name
    }

    private func assign(_ templateID: UUID?, to weekday: Int) {
        if let existing = assignments.first(where: { $0.weekday == weekday }) {
            existing.templateID = templateID
        } else {
            context.insert(TemplateAssignment(weekday: weekday, templateID: templateID))
        }
    }

    private func createTemplate() {
        let name = newTemplateName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        context.insert(DayTemplate(name: name))
        newTemplateName = ""
    }

    private func deleteTemplates(at offsets: IndexSet) {
        for index in offsets {
            let template = templates[index]
            // Clear any weekday still pointing at it, or Today would look for a
            // template that no longer exists.
            for assignment in assignments where assignment.templateID == template.id {
                assignment.templateID = nil
            }
            context.delete(template)
        }
    }
}

/// Editing the rows of one template.
struct TemplateEditor: View {
    @Bindable var template: DayTemplate
    @Environment(\.modelContext) private var context
    @Environment(\.categoryCatalog) private var catalog

    var body: some View {
        List {
            Section {
                TextField("Name", text: $template.name)
            }

            Section {
                ForEach(template.orderedRows) { row in
                    NavigationLink {
                        TemplateRowEditor(row: row)
                    } label: {
                        HStack(spacing: Spacing.sm) {
                            CategoryGlyph(style: catalog.style(row.categorySlug))
                                .frame(width: 24)
                            VStack(alignment: .leading, spacing: Spacing.xxs) {
                                Text(row.title)
                                Text("\(timeLabel(row.startMinuteOfDay)) · \(row.durationMinutes) min")
                                    .typeRole(.supporting)
                            }
                        }
                    }
                }
                .onDelete(perform: deleteRows)

                Button {
                    addRow()
                } label: {
                    Label("Add block", systemImage: "plus")
                }
            } header: {
                Text("Blocks").sectionHeader()
            }

            Section {
                EmptyView()
            } footer: {
                Text("When you add this template to a day, anything that clashes with a meeting moves to the next free slot. If nothing fits, it goes to your inbox instead of being dropped.").sectionFooter()
            }
        }
        .navigationTitle(template.name.isEmpty ? "Template" : template.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func timeLabel(_ minuteOfDay: Int) -> String {
        String(format: "%02d:%02d", minuteOfDay / 60, minuteOfDay % 60)
    }

    private func addRow() {
        // Start the new row after the last one, so building a day is sequential.
        let start = template.orderedRows.last.map { $0.startMinuteOfDay + $0.durationMinutes } ?? 9 * 60
        // Nobody chose a category, so not an archived one ("not offered for new work", UI spec 1.2).
        let row = TemplateRow(title: DefaultTitles.newBlock,
                              startMinuteOfDay: min(start, 23 * 60),
                              durationMinutes: 60,
                              categoryRaw: catalog.defaultSlugForNewWork)
        row.template = template
        context.insert(row)
    }

    private func deleteRows(at offsets: IndexSet) {
        let ordered = template.orderedRows
        for index in offsets { context.delete(ordered[index]) }
    }
}

/// One row of a template.
struct TemplateRowEditor: View {
    @Bindable var row: TemplateRow

    var body: some View {
        Form {
            Section {
                TextField("Title", text: $row.title)
                DatePicker("Starts", selection: startBinding, displayedComponents: .hourAndMinute)
                Stepper("\(row.durationMinutes) minutes", value: $row.durationMinutes, in: 5...480, step: 5)
            }
            CategoryPickerSection(selection: categoryBinding)
        }
        // The row's own title, as the template editor titles itself with the template's name. An
        // emptied field falls back to "Block" so the bar is never blank.
        .navigationTitle(row.title.isEmpty ? "Block" : row.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    /// Template times are wall-clock minutes, not dates — they get applied to
    /// whatever day you add them to. The picker needs a Date, so this maps between
    /// them against an arbitrary reference day.
    private var startBinding: Binding<Date> {
        Binding {
            Calendar.current.startOfDay(for: .now)
                .addingTimeInterval(TimeInterval(row.startMinuteOfDay * 60))
        } set: { newValue in
            let parts = Calendar.current.dateComponents([.hour, .minute], from: newValue)
            row.startMinuteOfDay = (parts.hour ?? 9) * 60 + (parts.minute ?? 0)
        }
    }

    /// The row stores a non-optional slug; the picker's binding is optional so the block sheet
    /// can share it. A nil can only come from the picker's own no-op rule, so it is ignored.
    private var categoryBinding: Binding<String?> {
        Binding { row.categorySlug } set: { if let slug = $0 { row.categorySlug = slug } }
    }
}
