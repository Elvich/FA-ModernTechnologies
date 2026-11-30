import SwiftUI

@MainActor
@Observable
final class AppSession {
    private let api: APIClient
    private(set) var account: Account?
    var sessionMessage: String?
    private var token: String?
    private var accountRefresh = 0

    init(api: APIClient) {
        self.api = api
    }

    func signIn(username: String, password: String, register: Bool) async throws {
        let credentials = Credentials(username: username, password: password)
        let response = try await api.signIn(credentials, register: register)
        try Task.checkCancellation()
        token = response.token
        account = response.user
        sessionMessage = nil
    }

    func authorized<T>(_ operation: (APIClient, String) async throws -> T) async throws -> T {
        guard let activeToken = token else { throw CancellationError() }
        do {
            let result = try await operation(api, activeToken)
            guard activeToken == token else { throw CancellationError() }
            return result
        } catch {
            guard activeToken == token else { throw CancellationError() }
            if let rejection = error as? APIError {
                if rejection.unauthorized {
                    expireSession()
                    throw CancellationError()
                }
                if rejection.status == 403 {
                    await refreshAccount()
                    guard activeToken == token else { throw CancellationError() }
                }
            }
            throw error
        }
    }

    func refreshAccount() async {
        guard let activeToken = token else { return }
        accountRefresh += 1
        let revision = accountRefresh
        do {
            let user = try await api.me(token: activeToken)
            if activeToken == token && revision == accountRefresh { account = user }
        } catch let error as APIError where error.unauthorized && activeToken == token {
            expireSession()
        } catch {
            // Each protected action reports its own connection error.
        }
    }

    private func expireSession() {
        token = nil
        account = nil
        sessionMessage = "Сеанс завершился. Войдите снова."
    }

    func signOut() async throws {
        guard let activeToken = token else { return }
        do {
            try await api.signOut(token: activeToken)
        } catch let error as APIError where error.unauthorized {
            // The server has already ended this session.
        }
        if activeToken == token {
            token = nil
            account = nil
        }
    }
}

@main
struct UniversityDirectoryApp: App {
    @Environment(\.scenePhase) private var phase
    @State private var session = AppSession(api: .live)

    var body: some Scene {
        WindowGroup {
            Group {
                if let account = session.account {
                    MainTabs(account: account)
                        .id(account)
                } else {
                    SignInView()
                }
            }
            .environment(session)
            .tint(DirectoryTheme.accent)
            .task(id: phase) {
                if phase == .active {
                    await session.refreshAccount()
                }
            }
        }
    }
}

private struct MainTabs: View {
    let account: Account

    var body: some View {
        TabView {
            NavigationStack { EntryListView(account: account) }
                .tabItem { Label("Справочник", systemImage: "books.vertical") }

            NavigationStack { StatisticsView(account: account) }
                .tabItem { Label("Статистика", systemImage: "chart.bar.xaxis") }

            if account.role == .admin {
                NavigationStack { UsersView(account: account) }
                    .tabItem { Label("Роли", systemImage: "person.2.badge.gearshape") }
            }

            NavigationStack { ProfileView(account: account) }
                .tabItem { Label("Профиль", systemImage: "person.crop.circle") }
        }
    }
}
