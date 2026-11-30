import XCTest

final class UniversityDirectoryUITests: XCTestCase {
    private let password = "University2026!"

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testStudentRegistersAndReadsPublishedDirectory() {
        let app = XCUIApplication()
        app.launch()
        let suffix = UUID().uuidString.prefix(8).lowercased()
        app.buttons["auth.toggleMode"].tap()
        authenticate(app, username: "ui_\(suffix)", password: password)

        let admissions = entryRow(app, containing: "Приёмная комиссия")
        XCTAssertTrue(admissions.waitForExistence(timeout: 12), authenticationError(app))
        XCTAssertFalse(app.buttons["entries.add"].exists)
        XCTAssertFalse(app.tabBars.buttons["Роли"].exists)

        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 8))
        search.tap()
        search.typeText("library@university.example")
        XCTAssertTrue(admissions.waitForNonExistence(timeout: 8))

        let entry = entryRow(app, containing: "Научная библиотека")
        XCTAssertTrue(entry.waitForExistence(timeout: 8))
        entry.tap()

        waitForStatus(app, "Опубликована")
        XCTAssertTrue(detail(app, identifier: "entry.contact").exists)
        XCTAssertTrue(detail(app, identifier: "entry.hours").exists)
        XCTAssertFalse(app.buttons["entry.changeStatus"].exists)
        XCTAssertFalse(app.buttons["entry.edit"].exists)
        XCTAssertFalse(app.buttons["entry.delete"].exists)

        app.tabBars.buttons["Статистика"].tap()
        let users = app.descendants(matching: .any).matching(identifier: "statistics.users").firstMatch
        XCTAssertTrue(users.waitForExistence(timeout: 12))
        app.tabBars.buttons["Профиль"].tap()
        app.buttons["profile.about"].tap()
        XCTAssertTrue(app.navigationBars["Об авторе"].waitForExistence(timeout: 8))
    }

    @MainActor
    func testEditorSubmitsDraftAndAdministratorPublishesIt() {
        let app = XCUIApplication()
        app.launch()
        authenticate(app, username: "demo_editor", password: password)

        let suffix = UUID().uuidString.prefix(8).lowercased()
        let discardedTitle = "Temporary desk \(suffix)"
        let title = "Study advice \(suffix)"
        createEntry(app, title: discardedTitle)
        let discarded = entryRow(app, containing: discardedTitle)
        XCTAssertTrue(discarded.waitForExistence(timeout: 12))
        discarded.tap()
        waitForStatus(app, "Черновик")
        actionButton(app, identifier: "entry.delete").tap()
        app.buttons["Удалить"].tap()
        XCTAssertTrue(app.buttons["entries.add"].waitForExistence(timeout: 12))
        XCTAssertTrue(discarded.waitForNonExistence(timeout: 8))

        createEntry(app, title: title)
        let draft = entryRow(app, containing: title)
        XCTAssertTrue(draft.waitForExistence(timeout: 12))
        draft.tap()
        waitForStatus(app, "Черновик")
        actionButton(app, identifier: "entry.edit").tap()
        let categoryPicker = app.descendants(matching: .any)["editor.category"]
        XCTAssertTrue(categoryPicker.waitForExistence(timeout: 8))
        categoryPicker.tap()
        let library = app.buttons["Библиотека"]
        XCTAssertTrue(library.waitForExistence(timeout: 8))
        library.tap()
        let saveEntry = app.buttons["editor.save"]
        saveEntry.tap()
        XCTAssertTrue(saveEntry.waitForNonExistence(timeout: 12))

        let transition = actionButton(app, identifier: "entry.changeStatus")
        XCTAssertEqual(transition.label, "Отправить на проверку")
        transition.tap()
        waitForStatus(app, "На проверке")
        XCTAssertFalse(app.buttons["entry.edit"].exists)
        XCTAssertFalse(transition.exists)

        signOut(app)
        authenticate(app, username: "demo_admin", password: password)
        let pending = entryRow(app, containing: title)
        XCTAssertTrue(pending.waitForExistence(timeout: 12), authenticationError(app))
        XCTAssertTrue(pending.label.contains("Библиотека"))
        pending.tap()
        waitForStatus(app, "На проверке")
        let publish = actionButton(app, identifier: "entry.changeStatus")
        XCTAssertEqual(publish.label, "Опубликовать")
        publish.tap()
        waitForStatus(app, "Опубликована")
        XCTAssertFalse(publish.exists)

        let roles = app.tabBars.buttons["Роли"]
        XCTAssertTrue(roles.waitForExistence(timeout: 8))
        roles.tap()
        let editor = app.buttons["users.row.demo_editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 8))
        editor.tap()
        XCTAssertTrue(app.navigationBars["Изменить роль"].waitForExistence(timeout: 8))
        let save = app.buttons["role.save"]
        XCTAssertTrue(save.exists)
        XCTAssertFalse(save.isEnabled)
    }

    @MainActor
    private func createEntry(_ app: XCUIApplication, title: String) {
        let add = app.buttons["entries.add"]
        XCTAssertTrue(add.waitForExistence(timeout: 12), authenticationError(app))
        add.tap()
        let name = app.textFields["editor.title"]
        XCTAssertTrue(name.waitForExistence(timeout: 8))
        name.tap()
        name.typeText(title)
        let contact = app.textFields["editor.contact"]
        contact.tap()
        contact.typeText("Room 103")
        let hours = app.textFields["editor.hours"]
        hours.tap()
        hours.typeText("09:00-16:00")
        let description = app.textViews["editor.description"]
        description.tap()
        description.typeText("Advising sessions for students")
        app.buttons["editor.save"].tap()
    }

    @MainActor
    private func authenticate(_ app: XCUIApplication, username: String, password: String) {
        let name = app.textFields["auth.username"]
        let togglePassword = app.buttons["auth.togglePassword"]
        let passwordField = app.textFields["auth.visiblePassword"]
        XCTAssertTrue(name.waitForExistence(timeout: 8))
        name.tap()
        name.typeText(username)
        togglePassword.tap()
        XCTAssertTrue(passwordField.waitForExistence(timeout: 8))
        passwordField.tap()
        passwordField.typeText(password)
        XCTAssertTrue((passwordField.value as? String) == password, "Password field did not receive the full input.")
        app.buttons["auth.submit"].tap()
    }

    @MainActor
    private func signOut(_ app: XCUIApplication) {
        app.tabBars.buttons["Профиль"].tap()
        app.buttons["profile.signOut"].tap()
        XCTAssertTrue(app.textFields["auth.username"].waitForExistence(timeout: 8))
    }

    @MainActor
    private func authenticationError(_ app: XCUIApplication) -> String {
        let message = app.staticTexts["server.error"]
        return message.exists ? message.label : "The authenticated screen did not open."
    }

    @MainActor
    private func detail(_ app: XCUIApplication, identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    @MainActor
    private func waitForStatus(_ app: XCUIApplication, _ title: String) {
        let badge = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier == %@ AND label CONTAINS %@", "entry.status", title)
        ).firstMatch
        XCTAssertTrue(badge.waitForExistence(timeout: 10))
    }

    @MainActor
    private func actionButton(_ app: XCUIApplication, identifier: String) -> XCUIElement {
        let button = app.buttons[identifier]
        for _ in 0..<3 {
            if button.exists && button.isHittable { return button }
            app.swipeUp()
        }
        XCTAssertTrue(button.isHittable, "Action \(identifier) is out of reach.")
        return button
    }

    @MainActor
    private func entryRow(_ app: XCUIApplication, containing title: String) -> XCUIElement {
        let rows = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "entry.row."))
        return rows.matching(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
    }
}
