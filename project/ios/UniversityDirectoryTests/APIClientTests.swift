import Foundation
import UIKit
import XCTest
@testable import UniversityDirectory

final class APIClientTests: XCTestCase {
    @MainActor
    func testUniversityFontsAreAvailableToTheApp() {
        XCTAssertNotNil(UIFont(name: "OpenSans-Regular", size: 17))
        XCTAssertNotNil(UIFont(name: "OpenSansRoman-SemiBold", size: 16))
    }

    func testEntryQueryAndTimestampDecoding() async throws {
        let baseURL = try XCTUnwrap(URL(string: "https://example.org"))
        let client = APIClient(baseURL: baseURL) { request in
            let url = try XCTUnwrap(request.url)
            let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
            XCTAssertEqual(url.path, "/api/v1/entries")
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-token")
            XCTAssertEqual(components.queryItems, [
                URLQueryItem(name: "q", value: "С++ & сеть"),
                URLQueryItem(name: "sort", value: "title"),
                URLQueryItem(name: "direction", value: "asc")
            ])
            XCTAssertTrue(url.absoluteString.contains("%2B%2B"))
            let body = Data("""
            [{"id":13,"title":"C++","category":"ACADEMIC","description":"Описание","contact":"Аудитория 301","hours":"10:00–15:00","status":"PUBLISHED","author":"tester",
            "createdAt":"2026-11-30T05:30:01Z","updatedAt":"2026-11-30T05:30:01.123456Z",
            "canEdit":true,"canDelete":true,"canChangeStatus":false}]
            """.utf8)
            let response = try XCTUnwrap(HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil))
            return (body, response)
        }
        let filter = EntryFilter(query: "С++ & сеть", sort: .title, direction: .asc)
        let entries = try await client.entries(filter, token: "test-token")
        let entry = try XCTUnwrap(entries.first)
        XCTAssertEqual(entry.id, 13)
        XCTAssertEqual(entry.status, .published)
        XCTAssertEqual(entry.category, .academic)
        XCTAssertEqual(entry.contact, "Аудитория 301")
        XCTAssertEqual(entry.hours, "10:00–15:00")
        XCTAssertTrue(entry.canEdit)
        XCTAssertGreaterThan(entry.updatedAt, entry.createdAt)
    }

    func testServerMessageMakesExpiredSessionDetectable() async throws {
        let baseURL = try XCTUnwrap(URL(string: "https://example.org"))
        let client = APIClient(baseURL: baseURL) { request in
            let url = try XCTUnwrap(request.url)
            let response = try XCTUnwrap(HTTPURLResponse(url: url, statusCode: 401, httpVersion: nil, headerFields: nil))
            return (Data(#"{"message":"Войдите снова."}"#.utf8), response)
        }
        do {
            _ = try await client.me(token: "expired")
            XCTFail("Expected a rejected request")
        } catch let error as APIError {
            XCTAssertTrue(error.unauthorized)
            XCTAssertEqual(error.localizedDescription, "Войдите снова.")
        }
    }

    func testBackendConfigurationAcceptsOnlyHTTPSOverrides() throws {
        XCTAssertNil(APIClient.serverURL("http://example.org"))
        XCTAssertNil(APIClient.serverURL("https://name:secret@example.org"))
        XCTAssertEqual(APIClient.serverURL("https://example.org")?.host, "example.org")
        #if DEBUG && targetEnvironment(simulator)
        XCTAssertEqual(APIClient.serverURL("")?.absoluteString, "http://127.0.0.1:8086")
        #endif
    }

    @MainActor
    func testForbiddenRequestRefreshesLocalRoleFromServer() async throws {
        let baseURL = try XCTUnwrap(URL(string: "https://example.org"))
        let client = APIClient(baseURL: baseURL) { request in
            let url = try XCTUnwrap(request.url)
            let status: Int
            let json: String
            switch url.path {
            case "/api/v1/auth/login":
                status = 200
                json = #"{"token":"current","user":{"id":7,"username":"member","role":"ADMIN"}}"#
            case "/api/v1/users":
                status = 403
                json = #"{"message":"Доступ запрещён."}"#
            case "/api/v1/auth/me":
                status = 200
                XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer current")
                json = #"{"id":7,"username":"member","role":"STUDENT"}"#
            default:
                XCTFail("Unexpected endpoint: \(url.path)")
                throw APIError.invalidResponse
            }
            let response = try XCTUnwrap(HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil))
            return (Data(json.utf8), response)
        }
        let session = AppSession(api: client)
        try await session.signIn(username: "member", password: "password", register: false)
        XCTAssertEqual(session.account?.role, .admin)
        do {
            _ = try await session.authorized { api, token in try await api.users(token: token) }
            XCTFail("Expected a rejected request")
        } catch let error as APIError {
            XCTAssertEqual(error.status, 403)
        }
        XCTAssertEqual(session.account?.role, .student)
    }
}
