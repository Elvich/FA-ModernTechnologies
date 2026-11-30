import Foundation

enum UserRole: String, Codable, CaseIterable, Identifiable, Sendable {
    case student = "STUDENT"
    case editor = "EDITOR"
    case admin = "ADMIN"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .student: "Студент"
        case .editor: "Редактор"
        case .admin: "Администратор"
        }
    }
}

struct Account: Decodable, Hashable, Identifiable, Sendable {
    let id: Int64
    let username: String
    let role: UserRole
}

struct Credentials: Encodable, Sendable {
    let username: String
    let password: String
}

struct SignInResponse: Decodable, Sendable {
    let token: String
    let user: Account
}

enum EntryCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case admissions = "ADMISSIONS"
    case academic = "ACADEMIC"
    case library = "LIBRARY"
    case studentServices = "STUDENT_SERVICES"
    case campus = "CAMPUS"
    case other = "OTHER"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .admissions: "Поступление"
        case .academic: "Учёба"
        case .library: "Библиотека"
        case .studentServices: "Студенческие службы"
        case .campus: "Кампус"
        case .other: "Другое"
        }
    }
}

enum EntryStatus: String, Codable, CaseIterable, Identifiable, Sendable {
    case draft = "DRAFT"
    case inReview = "IN_REVIEW"
    case published = "PUBLISHED"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .draft: "Черновик"
        case .inReview: "На проверке"
        case .published: "Опубликована"
        }
    }

    var action: String? {
        switch self {
        case .draft: "Отправить на проверку"
        case .inReview: "Опубликовать"
        case .published: nil
        }
    }

    var next: EntryStatus? {
        switch self {
        case .draft: .inReview
        case .inReview: .published
        case .published: nil
        }
    }
}

struct Entry: Decodable, Identifiable, Hashable, Sendable {
    let id: Int64
    let title: String
    let category: EntryCategory
    let description: String
    let contact: String
    let hours: String
    let status: EntryStatus
    let author: String
    let createdAt: Date
    let updatedAt: Date
    let canEdit: Bool
    let canDelete: Bool
    let canChangeStatus: Bool
}

struct EntryDraft: Encodable, Sendable {
    var title = ""
    var category: EntryCategory = .academic
    var description = ""
    var contact = ""
    var hours = ""

    init(entry: Entry? = nil) {
        if let entry {
            title = entry.title
            category = entry.category
            description = entry.description
            contact = entry.contact
            hours = entry.hours
        }
    }

    var hasRequiredFields: Bool {
        [title, description, contact, hours].allSatisfy {
            !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }
}

enum EntrySort: String, CaseIterable, Identifiable, Sendable {
    case updatedAt
    case title
    case category

    var id: String { rawValue }

    var label: String {
        switch self {
        case .updatedAt: "Дата обновления"
        case .title: "Название"
        case .category: "Категория"
        }
    }
}

enum SortDirection: String, CaseIterable, Identifiable, Sendable {
    case asc
    case desc

    var id: String { rawValue }
    var label: String { self == .asc ? "По возрастанию" : "По убыванию" }
}

struct EntryFilter: Equatable, Sendable {
    var query = ""
    var sort: EntrySort = .updatedAt
    var direction: SortDirection = .desc
}

struct Statistics: Decodable, Sendable {
    let userCount: Int
    let entryCount: Int
    let averageReviewMinutes: Double?
    let draftCount: Int
    let inReviewCount: Int
    let publishedCount: Int

    func count(for status: EntryStatus) -> Int {
        switch status {
        case .draft: draftCount
        case .inReview: inReviewCount
        case .published: publishedCount
        }
    }
}
