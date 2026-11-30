import Charts
import SwiftUI

struct StatisticsView: View {
    let account: Account
    @Environment(AppSession.self) private var session
    @State private var statistics: Statistics?
    @State private var message: String?
    @State private var revision = 0

    var body: some View {
        List {
            if let statistics {
                statisticsBanner(statistics)
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                Section {
                    LabeledContent("Пользователей в системе", value: statistics.userCount.formatted())
                        .accessibilityIdentifier("statistics.users")
                        .listRowBackground(DirectoryTheme.surface)
                    LabeledContent("Среднее время проверки") {
                        if let minutes = statistics.averageReviewMinutes {
                            Text("\(minutes.formatted(.number.precision(.fractionLength(0...1)))) мин")
                        } else {
                            Text("Пока нет данных")
                        }
                    }
                    .listRowBackground(DirectoryTheme.surface)
                } header: {
                    Text("Сводка")
                } footer: {
                    Text("Время считается от отправки записи на проверку до её публикации.")
                }

                Section("Записи по статусам") {
                    if statistics.entryCount > 0 {
                        Chart(EntryStatus.allCases) { status in
                            BarMark(
                                x: .value("Статус", status.label),
                                y: .value("Записей", statistics.count(for: status))
                            )
                            .foregroundStyle(by: .value("Статус", status.label))
                            .cornerRadius(5)
                            .annotation(position: .top) {
                                Text(statistics.count(for: status).formatted())
                                    .font(.caption.weight(.semibold))
                            }
                        }
                        .chartForegroundStyleScale(domain: EntryStatus.allCases.map(\.label), range: EntryStatus.allCases.map(\.color))
                        .chartYScale(domain: 0...((EntryStatus.allCases.map { statistics.count(for: $0) }.max() ?? 0) + 1))
                        .chartLegend(.hidden)
                        .frame(minHeight: 160)
                        .padding(.vertical, 12)
                        .accessibilityIdentifier("statistics.chart")
                        .listRowBackground(DirectoryTheme.surface)
                    } else {
                        Text("Нет записей для построения диаграммы.")
                            .foregroundStyle(.secondary)
                    }
                }
            } else if let message {
                ErrorPanel(message) { revision += 1 }
            } else {
                ProgressView("Загрузка статистики…")
            }
        }
        .directoryListBackground()
        .navigationTitle("Статистика")
        .task(id: revision) { await load() }
        .refreshable { await load() }
    }

    private func statisticsBanner(_ statistics: Statistics) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Image(systemName: "chart.bar.xaxis")
                .font(.title3.weight(.medium))
                .foregroundStyle(DirectoryTheme.lightTeal)
                .accessibilityHidden(true)
            Text(statistics.entryCount.formatted())
                .font(DirectoryTheme.heroTitle.monospacedDigit())
                .foregroundStyle(.white)
            Text(account.role == .student ? "Опубликованных записей" : "Доступных записей")
                .font(DirectoryTheme.subheadline)
                .foregroundStyle(DirectoryTheme.onBrand)
        }
        .accessibilityElement(children: .combine)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(19)
        .background { BrandPanel(cornerRadius: 20) }
    }

    private func load() async {
        message = nil
        do {
            statistics = try await session.authorized { api, token in try await api.statistics(token: token) }
        } catch is CancellationError {
            return
        } catch {
            statistics = nil
            message = error.localizedDescription
        }
    }
}

struct UsersView: View {
    let account: Account
    @Environment(AppSession.self) private var session
    @State private var users: [Account]?
    @State private var message: String?
    @State private var revision = 0

    var body: some View {
        List {
            if let users {
                if users.isEmpty {
                    ContentUnavailableView("Пользователей пока нет", systemImage: "person.2")
                }
                ForEach(users) { user in
                    if user.id == account.id {
                        LabeledContent("\(user.username) (вы)", value: user.role.label)
                    } else {
                        NavigationLink {
                            RoleEditor(user: user) { updated in
                                if let index = self.users?.firstIndex(where: { $0.id == updated.id }) {
                                    self.users?[index] = updated
                                }
                            }
                        } label: {
                            LabeledContent(user.username, value: user.role.label)
                        }
                        .accessibilityIdentifier("users.row.\(user.username)")
                    }
                }
            } else if let message {
                ErrorPanel(message) { revision += 1 }
            } else {
                ProgressView("Загрузка пользователей…")
            }
        }
        .directoryListBackground()
        .navigationTitle("Роли пользователей")
        .task(id: revision) { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        message = nil
        do {
            users = try await session.authorized { api, token in try await api.users(token: token) }
        } catch is CancellationError {
            return
        } catch {
            users = nil
            message = error.localizedDescription
        }
    }
}

private struct RoleEditor: View {
    let user: Account
    let onUpdate: (Account) -> Void

    @Environment(AppSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var role: UserRole
    @State private var message: String?
    @State private var saving = false

    init(user: Account, onUpdate: @escaping (Account) -> Void) {
        self.user = user
        self.onUpdate = onUpdate
        _role = State(initialValue: user.role)
    }

    var body: some View {
        Form {
            Section("У пользователя \(user.username)") {
                Picker("Роль", selection: $role) {
                    ForEach(UserRole.allCases) { role in
                        Text(role.label).tag(role)
                    }
                }
                .pickerStyle(.inline)
                .accessibilityIdentifier("role.picker")
                .disabled(saving)
            }
            if let message {
                ErrorPanel(message)
            }
        }
        .directoryListBackground()
        .navigationTitle("Изменить роль")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Сохранить", action: save)
                    .disabled(role == user.role || saving)
                    .accessibilityIdentifier("role.save")
            }
        }
    }

    private func save() {
        let selectedRole = role
        message = nil
        saving = true
        Task {
            defer { saving = false }
            do {
                let updated = try await session.authorized { api, token in
                    try await api.changeRole(id: user.id, role: selectedRole, token: token)
                }
                onUpdate(updated)
                dismiss()
            } catch is CancellationError {
                return
            } catch {
                message = error.localizedDescription
            }
        }
    }
}

struct ProfileView: View {
    let account: Account

    @Environment(AppSession.self) private var session
    @State private var message: String?
    @State private var signingOut = false

    var body: some View {
        List {
            profileBanner
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            Section {
                NavigationLink {
                    AuthorView()
                } label: {
                    Label("Об авторе", systemImage: "info.circle")
                }
                .accessibilityIdentifier("profile.about")
                .listRowBackground(DirectoryTheme.surface)
            }
            Section {
                if let message { ErrorPanel(message) }
                Button("Выйти", role: .destructive, action: signOut)
                    .accessibilityIdentifier("profile.signOut")
                    .disabled(signingOut)
                    .listRowBackground(DirectoryTheme.surface)
            }
        }
        .directoryListBackground()
        .navigationTitle("Профиль")
    }

    private var profileBanner: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: "person.crop.circle")
                .font(.title2)
                .foregroundStyle(DirectoryTheme.lightTeal)
                .accessibilityHidden(true)
            Text(account.username)
                .font(DirectoryTheme.entryTitle)
                .foregroundStyle(.white)
            Text(account.role.label)
                .font(DirectoryTheme.subheadline)
                .foregroundStyle(DirectoryTheme.onBrand)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(19)
        .background { BrandPanel(cornerRadius: 20) }
    }

    private func signOut() {
        message = nil
        signingOut = true
        Task {
            defer { signingOut = false }
            do {
                try await session.signOut()
            } catch is CancellationError {
                return
            } catch {
                message = error.localizedDescription
            }
        }
    }
}

private struct AuthorView: View {
    var body: some View {
        List {
            Section("Автор") {
                LabeledContent("ФИО", value: AuthorDetails.name)
                LabeledContent("Группа", value: AuthorDetails.group)
                LabeledContent("Контакты", value: AuthorDetails.contact)
            }
            Section("Опыт работы с технологиями") {
                Text(AuthorDetails.experience)
            }
            Section("Период проекта") {
                LabeledContent("Начало", value: AuthorDetails.started)
                LabeledContent("Завершение", value: AuthorDetails.finished)
            }
        }
        .directoryListBackground()
        .navigationTitle("Об авторе")
    }
}
