import SwiftUI

struct SignInView: View {
    private enum Field: Hashable { case username, password }

    @Environment(AppSession.self) private var session
    @FocusState private var focus: Field?
    @State private var username = ""
    @State private var password = ""
    @State private var passwordVisible = false
    @State private var register = false
    @State private var errorMessage: String?
    @State private var isSubmitting = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if focus == nil {
                    hero
                } else {
                    Label("Справочник университета", systemImage: "building.columns.fill")
                        .font(DirectoryTheme.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                        .background { BrandPanel(cornerRadius: 16) }
                        .accessibilityAddTraits(.isHeader)
                }
                VStack(alignment: .leading, spacing: 16) {
                    Text(register ? "Создать аккаунт" : "Вход")
                        .font(DirectoryTheme.entryTitle)
                        .foregroundStyle(DirectoryTheme.heading)
                        .accessibilityAddTraits(.isHeader)
                    if let errorMessage = errorMessage ?? session.sessionMessage {
                        ErrorPanel(errorMessage)
                    }
                    input("Логин", symbol: "person") {
                        TextField("Введите логин", text: $username)
                            .font(DirectoryTheme.body)
                            .textContentType(.username)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .focused($focus, equals: .username)
                            .submitLabel(.next)
                            .onSubmit { focus = .password }
                            .accessibilityLabel("Логин")
                            .accessibilityIdentifier("auth.username")
                    }
                    input("Пароль", symbol: "lock") {
                        passwordInput
                        Button {
                            focus = nil
                            passwordVisible.toggle()
                        } label: {
                            Image(systemName: passwordVisible ? "eye.slash" : "eye")
                                .foregroundStyle(.secondary)
                                .frame(width: 44, height: 44)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(passwordVisible ? "Скрыть пароль" : "Показать пароль")
                        .accessibilityIdentifier("auth.togglePassword")
                    }
                    if register {
                        Text("Логин от 3 до 40 символов, пароль от 8 символов.")
                            .font(DirectoryTheme.caption)
                            .foregroundStyle(.secondary)
                    }
                    Button(action: submit) {
                        Group {
                            if isSubmitting {
                                ProgressView().tint(.white).accessibilityLabel("Подключение")
                            } else {
                                Text(register ? "Зарегистрироваться" : "Войти")
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .universityPrimaryAction()
                    .controlSize(.large)
                    .font(DirectoryTheme.headline)
                    .disabled(isSubmitting || username.isEmpty || password.isEmpty)
                    .accessibilityIdentifier("auth.submit")

                    Button(register ? "Уже есть аккаунт? Войти" : "Создать аккаунт") {
                        register.toggle()
                        password = ""
                        passwordVisible = false
                        session.sessionMessage = nil
                        errorMessage = nil
                    }
                    .font(DirectoryTheme.headline)
                    .frame(maxWidth: .infinity)
                    .disabled(isSubmitting)
                    .accessibilityIdentifier("auth.toggleMode")
                }
                .padding(20)
                .background {
                    let shape = RoundedRectangle(cornerRadius: 25)
                    shape.fill(DirectoryTheme.surface)
                        .overlay {
                            shape.strokeBorder(
                                LinearGradient(
                                    colors: [DirectoryTheme.rim, DirectoryTheme.accent.opacity(0.12)],
                                    startPoint: .topLeading, endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                        }
                        .shadow(color: DirectoryTheme.indigo.opacity(0.13), radius: 20, x: 0, y: 11)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 18)
            .frame(maxWidth: 540)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .background { DirectoryBackdrop() }
    }

    private var passwordInput: some View {
        Group {
            if passwordVisible {
                TextField("Введите пароль", text: $password)
                    .accessibilityIdentifier("auth.visiblePassword")
            } else {
                SecureField("Введите пароль", text: $password)
                    .textContentType(register ? nil : .password)
                    .accessibilityIdentifier("auth.password")
            }
        }
        .font(DirectoryTheme.body)
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .focused($focus, equals: .password)
        .submitLabel(.go)
        .onSubmit(submit)
        .accessibilityLabel("Пароль")
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: "building.columns.fill")
                .font(.system(size: 21, weight: .medium))
                .foregroundStyle(DirectoryTheme.onBrand)
                .frame(width: 43, height: 43)
                .background {
                    let shape = RoundedRectangle(cornerRadius: 13)
                    shape.fill(LinearGradient(
                        colors: [.white.opacity(0.24), DirectoryTheme.teal.opacity(0.22), .white.opacity(0.05)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ))
                    .overlay { shape.strokeBorder(.white.opacity(0.23), lineWidth: 1) }
                }
                .accessibilityHidden(true)
            Text("Справочник университета")
                .font(DirectoryTheme.heroTitle)
                .foregroundStyle(.white)
                .accessibilityAddTraits(.isHeader)
            Text("Контакты, часы работы и услуги университетских служб.")
                .foregroundStyle(DirectoryTheme.onBrand)
                .font(DirectoryTheme.subheadline)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(24)
        .background { BrandPanel(showsLens: true) }
        .shadow(color: DirectoryTheme.indigo.opacity(0.19), radius: 15, x: 0, y: 7)
    }

    private func input<Content: View>(
        _ label: String, symbol: String, @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(label)
                .font(DirectoryTheme.headline)
                .foregroundStyle(DirectoryTheme.heading)
                .accessibilityHidden(true)
            HStack(spacing: 10) {
                Image(systemName: symbol).foregroundStyle(DirectoryTheme.accent).accessibilityHidden(true)
                content()
            }
            .padding(.leading, 12)
            .padding(.trailing, 4)
            .frame(minHeight: 48)
            .background(DirectoryTheme.field, in: RoundedRectangle(cornerRadius: 12))
        }
    }

    private func submit() {
        guard !isSubmitting, !username.isEmpty, !password.isEmpty else { return }
        let username = username
        let password = password
        let register = register
        focus = nil
        passwordVisible = false
        isSubmitting = true
        errorMessage = nil
        session.sessionMessage = nil
        Task {
            defer { isSubmitting = false }
            do {
                try await session.signIn(username: username, password: password, register: register)
                self.password = ""
            } catch is CancellationError {
                return
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
