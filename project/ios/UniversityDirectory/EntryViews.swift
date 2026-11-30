import SwiftUI

struct EntryListView: View {
    private struct Request: Equatable {
        let filter: EntryFilter
        let revision: Int
        let role: UserRole
    }

    let account: Account
    @Environment(AppSession.self) private var session
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var filter = EntryFilter()
    @State private var entries: [Entry] = []
    @State private var revision = 0
    @State private var isLoading = true
    @State private var message: String?
    @State private var adding = false

    private var request: Request { Request(filter: filter, revision: revision, role: account.role) }
    private var canCreate: Bool { account.role != .student }

    var body: some View {
        List {
            if filter.query.isEmpty && !entries.isEmpty {
                directoryBanner
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }
            Section {
                if let message {
                    ErrorPanel(message) { revision += 1 }
                }
                if isLoading && entries.isEmpty {
                    HStack {
                        Spacer()
                        ProgressView("Загрузка справочника…")
                        Spacer()
                    }
                    .padding(.vertical, 22)
                } else if entries.isEmpty && message == nil {
                    ContentUnavailableView(
                        filter.query.isEmpty ? "Записей пока нет" : "Ничего не найдено",
                        systemImage: filter.query.isEmpty ? "tray" : "magnifyingglass",
                        description: Text(emptyDescription)
                    )
                } else {
                    ForEach(entries) { entry in
                        NavigationLink {
                            EntryDetailView(entryID: entry.id) { revision += 1 }
                        } label: {
                            EntryRow(entry: entry, showsStatus: canCreate)
                        }
                        .accessibilityIdentifier("entry.row.\(entry.id)")
                        .listRowBackground(DirectoryTheme.surface)
                    }
                }
            } header: {
                if !entries.isEmpty {
                    if typeSize <= .large {
                        HStack(spacing: EntryColumns.spacing) {
                            Text("Название").frame(maxWidth: .infinity, alignment: .leading)
                            Text("Категория").frame(width: EntryColumns.category, alignment: .leading)
                        }
                        .font(DirectoryTheme.caption)
                        .foregroundStyle(DirectoryTheme.heading)
                        .padding(.trailing, EntryColumns.disclosure)
                        .textCase(nil)
                        .accessibilityHidden(true)
                    } else {
                        Text("\(entries.count) в списке")
                    }
                }
            }
        }
        .directoryListBackground()
        .accessibilityIdentifier("entries.list")
        .navigationTitle("Справочник")
        .searchable(text: $filter.query, prompt: "Название, описание или контакты")
        .refreshable { await load(request) }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Menu {
                    Picker("Критерий", selection: $filter.sort) {
                        ForEach(EntrySort.allCases) { sort in
                            Text(sort.label).tag(sort)
                        }
                    }
                    Picker("Порядок", selection: $filter.direction) {
                        ForEach(SortDirection.allCases) { direction in
                            Text(direction.label).tag(direction)
                        }
                    }
                } label: {
                    Label("Сортировка", systemImage: "arrow.up.arrow.down")
                }
                .accessibilityIdentifier("entries.sort")
            }
            ToolbarItem(placement: .topBarTrailing) {
                if canCreate {
                    Button { adding = true } label: {
                        Label("Новая запись", systemImage: "plus")
                    }
                    .accessibilityIdentifier("entries.add")
                }
            }
        }
        .sheet(isPresented: $adding) {
            EntryEditor(entry: nil) { _ in
                filter.query = ""
                revision += 1
            }
        }
        .task(id: request) {
            await load(request)
        }
    }

    private var directoryBanner: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Подразделения и услуги")
                .font(DirectoryTheme.entryTitle)
                .foregroundStyle(.white)
                .accessibilityAddTraits(.isHeader)
            Label {
                Text("Записей: \(entries.count.formatted())")
            } icon: {
                Image(systemName: "books.vertical")
            }
            .font(DirectoryTheme.caption)
            .foregroundStyle(DirectoryTheme.onBrand)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.white.opacity(0.14), in: Capsule())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(17)
        .background { BrandPanel(cornerRadius: 20) }
    }

    private var emptyDescription: String {
        if !filter.query.isEmpty { return "Попробуйте изменить поисковый запрос." }
        return canCreate
            ? "Добавьте запись о службе или ресурсе университета."
            : "Опубликованные записи появятся здесь."
    }

    private func load(_ snapshot: Request) async {
        isLoading = true
        message = nil
        do {
            if !snapshot.filter.query.isEmpty { try await Task.sleep(for: .milliseconds(220)) }
            let result = try await session.authorized { api, token in
                try await api.entries(snapshot.filter, token: token)
            }
            guard request == snapshot else { return }
            entries = result
            isLoading = false
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled, request == snapshot else { return }
            entries = []
            message = error.localizedDescription
            isLoading = false
        }
    }
}

private enum EntryColumns {
    static let spacing: CGFloat = 6
    static let category: CGFloat = 97
    static let disclosure: CGFloat = 18
}

private struct EntryRow: View {
    let entry: Entry
    let showsStatus: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            if typeSize <= .large {
                HStack(alignment: .firstTextBaseline, spacing: EntryColumns.spacing) {
                    HStack(alignment: .top, spacing: 9) {
                        CategoryGlyph(symbol: entry.category.symbol)
                        VStack(alignment: .leading, spacing: 6) {
                            heading
                            if showsStatus { StatusBadge(status: entry.status) }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    category
                        .frame(width: EntryColumns.category, alignment: .leading)
                }
            } else {
                VStack(alignment: .leading, spacing: 7) {
                    HStack(alignment: .center, spacing: 9) {
                        CategoryGlyph(symbol: entry.category.symbol)
                        heading
                    }
                    category
                    if showsStatus { StatusBadge(status: entry.status) }
                }
            }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(showsStatus
            ? "\(entry.title), \(entry.category.label), \(entry.status.label)"
            : "\(entry.title), \(entry.category.label)")
    }

    private var heading: some View {
        Text(entry.title)
            .font(DirectoryTheme.headline)
            .foregroundStyle(DirectoryTheme.heading)
            .lineLimit(typeSize <= .large ? 3 : nil)
    }

    private var category: some View {
        Text(entry.category.label)
            .font(DirectoryTheme.caption)
            .foregroundStyle(.primary.opacity(0.78))
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct EntryDetailView: View {
    let entryID: Int64
    let onChange: () -> Void

    @Environment(AppSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var current: Entry?
    @State private var message: String?
    @State private var isLoading = true
    @State private var isMutating = false
    @State private var confirmDelete = false
    @State private var editing = false

    var body: some View {
        List {
            if let current {
                Section {
                    VStack(alignment: .leading, spacing: 0) {
                        VStack(alignment: .leading, spacing: 8) {
                            Label(current.category.label, systemImage: current.category.symbol)
                                .font(DirectoryTheme.caption)
                                .foregroundStyle(DirectoryTheme.onBrand)
                            Text(current.title)
                                .font(DirectoryTheme.entryTitle)
                                .foregroundStyle(.white)
                                .accessibilityAddTraits(.isHeader)
                                .accessibilityIdentifier("entry.title")
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(17)
                        .background { BrandPanel(cornerRadius: 0) }
                        StatusBadge(status: current.status)
                            .accessibilityIdentifier("entry.status")
                            .padding(.horizontal, 17)
                            .padding(.top, 12)
                        Text(current.description)
                            .font(DirectoryTheme.body)
                            .textSelection(.enabled)
                            .padding(.horizontal, 17)
                            .padding(.top, 9)
                            .padding(.bottom, 15)
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(DirectoryTheme.surface)
                }
                Section("Контакты и часы работы") {
                    LabeledContent("Контакты") {
                        Text(current.contact).font(DirectoryTheme.body).textSelection(.enabled)
                    }
                        .accessibilityIdentifier("entry.contact")
                        .listRowBackground(DirectoryTheme.surface)
                    LabeledContent("Часы работы") {
                        Text(current.hours).font(DirectoryTheme.body).textSelection(.enabled)
                    }
                    .accessibilityIdentifier("entry.hours")
                    .listRowBackground(DirectoryTheme.surface)
                }
            }
            if let message {
                Section { ErrorPanel(message) { Task { await load() } } }
            }
            if isLoading {
                Section { ProgressView("Загрузка записи…") }
            } else if let current {
                if current.canChangeStatus, let action = current.status.action, let next = current.status.next {
                    Section {
                        Button {
                            changeStatus(next)
                        } label: {
                            Text(action).frame(maxWidth: .infinity)
                        }
                        .universityPrimaryAction()
                        .font(DirectoryTheme.headline)
                        .disabled(isMutating)
                        .accessibilityIdentifier("entry.changeStatus")
                        .listRowBackground(Color.clear)
                    }
                }
                if current.canEdit || current.canDelete {
                    Section {
                        if current.canEdit {
                            Button("Редактировать") { editing = true }
                                .accessibilityIdentifier("entry.edit")
                        }
                        if current.canDelete {
                            Button("Удалить запись", role: .destructive) { confirmDelete = true }
                                .accessibilityIdentifier("entry.delete")
                        }
                    }
                    .disabled(isMutating)
                }
                Section("О записи") {
                    LabeledContent("Автор", value: current.author)
                    LabeledContent("Создана", value: current.createdAt.formatted(.dateTime.day().month().year().hour().minute()))
                    LabeledContent("Обновлена", value: current.updatedAt.formatted(.dateTime.day().month().year().hour().minute()))
                }
            }
        }
        .directoryListBackground()
        .navigationTitle("Запись #\(entryID)")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Удалить запись?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Удалить", role: .destructive) { deleteEntry() }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Запись и её контакты будут удалены.")
        }
        .sheet(isPresented: $editing) {
            EntryEditor(entry: current, onAccessChange: showMutationError) { updated in
                current = updated
                onChange()
            }
        }
        .task { await load() }
    }

    private func load() async {
        guard !isMutating else { return }
        isLoading = true
        current = nil
        message = nil
        defer { isLoading = false }
        do {
            current = try await session.authorized { api, token in
                try await api.entry(id: entryID, token: token)
            }
        } catch is CancellationError {
            return
        } catch {
            message = error.localizedDescription
        }
    }

    private func changeStatus(_ status: EntryStatus) {
        isMutating = true
        message = nil
        Task {
            defer { isMutating = false }
            do {
                current = try await session.authorized { api, token in
                    try await api.changeEntryStatus(id: entryID, status: status, token: token)
                }
                onChange()
            } catch is CancellationError {
                return
            } catch {
                showMutationError(error)
            }
        }
    }

    private func deleteEntry() {
        isMutating = true
        message = nil
        Task {
            defer { isMutating = false }
            do {
                try await session.authorized { api, token in
                    try await api.deleteEntry(id: entryID, token: token)
                }
                onChange()
                dismiss()
            } catch is CancellationError {
                return
            } catch {
                showMutationError(error)
            }
        }
    }

    private func showMutationError(_ error: Error) {
        if let status = (error as? APIError)?.status, status == 403 || status == 404 {
            current = nil
            onChange()
        }
        message = error.localizedDescription
    }
}

private struct EntryEditor: View {
    let entry: Entry?
    let onAccessChange: ((Error) -> Void)?
    let onSave: (Entry) -> Void

    @Environment(AppSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var draft: EntryDraft
    @State private var message: String?
    @State private var saving = false

    init(entry: Entry?, onAccessChange: ((Error) -> Void)? = nil, onSave: @escaping (Entry) -> Void) {
        self.entry = entry
        self.onAccessChange = onAccessChange
        self.onSave = onSave
        _draft = State(initialValue: EntryDraft(entry: entry))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Название") {
                    TextField("Название службы или ресурса", text: $draft.title)
                        .accessibilityLabel("Название")
                        .accessibilityIdentifier("editor.title")
                    Picker("Категория", selection: $draft.category) {
                        ForEach(EntryCategory.allCases) { category in
                            Text(category.label).tag(category)
                        }
                    }
                    .accessibilityIdentifier("editor.category")
                }
                Section("Контакты и часы работы") {
                    TextField("Контакты", text: $draft.contact)
                        .accessibilityIdentifier("editor.contact")
                    TextField("Часы работы", text: $draft.hours)
                        .accessibilityIdentifier("editor.hours")
                }
                Section("Описание") {
                    TextEditor(text: $draft.description)
                        .frame(minHeight: 120)
                        .accessibilityLabel("Описание")
                        .accessibilityIdentifier("editor.description")
                }
                if let message {
                    Section { ErrorPanel(message) }
                }
                if saving {
                    Section { ProgressView("Сохранение…") }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .disabled(saving)
            .navigationTitle(entry == nil ? "Новая запись" : "Редактирование")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }.disabled(saving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить", action: save)
                        .disabled(saving || !draft.hasRequiredFields)
                        .accessibilityIdentifier("editor.save")
                }
            }
        }
        .interactiveDismissDisabled(saving)
    }

    private func save() {
        saving = true
        message = nil
        let submittedDraft = draft
        Task {
            defer { saving = false }
            do {
                let saved = try await session.authorized { api, token in
                    try await api.saveEntry(submittedDraft, id: entry?.id, token: token)
                }
                onSave(saved)
                dismiss()
            } catch is CancellationError {
                return
            } catch {
                if let onAccessChange, let status = (error as? APIError)?.status, status == 403 || status == 404 {
                    onAccessChange(error)
                    dismiss()
                    return
                }
                message = error.localizedDescription
            }
        }
    }
}
