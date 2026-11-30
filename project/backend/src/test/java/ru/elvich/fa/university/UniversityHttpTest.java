package ru.elvich.fa.university;

import static org.assertj.core.api.Assertions.assertThat;

import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.sql.DriverManager;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneId;
import java.time.ZoneOffset;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.core.env.Environment;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

@EnabledIfEnvironmentVariable(named = "TEST_DB_URL", matches = "jdbc:postgresql:.+")
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT, properties = {
        "server.address=127.0.0.1",
        "app.demo=false",
        "app.admin-username=test_admin",
        "app.admin-password=TestSupport2026!"
})
@Import(UniversityHttpTest.FixedClock.class)
class UniversityHttpTest {
    private static final String DB_URL = System.getenv("TEST_DB_URL");
    private static final String DB_USER = System.getenv().getOrDefault("TEST_DB_USER", "university");
    private static final String DB_PASSWORD = System.getenv().getOrDefault("TEST_DB_PASSWORD", "");
    private static final String SCHEMA = "university_test_" + UUID.randomUUID().toString().replace("-", "");
    private static final String PASSWORD = "TestSupport2026!";
    private static final Instant TODAY = Instant.parse("2026-11-30T10:00:00Z");

    @Autowired Environment environment;
    @Autowired TestClock clock;
    @Autowired JdbcClient jdbc;
    @Autowired DataBootstrap bootstrap;

    private final HttpClient client = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build();
    private final JsonMapper json = JsonMapper.builder().build();

    @DynamicPropertySource
    static void testDatabase(DynamicPropertyRegistry properties) {
        properties.add("spring.datasource.url",
                () -> DB_URL + (DB_URL.contains("?") ? "&" : "?") + "currentSchema=" + SCHEMA);
        properties.add("spring.datasource.username", () -> DB_USER);
        properties.add("spring.datasource.password", () -> DB_PASSWORD);
        properties.add("spring.flyway.default-schema", () -> SCHEMA);
    }

    @AfterAll
    static void removeTestSchema() throws Exception {
        try (var conn = DriverManager.getConnection(DB_URL, DB_USER, DB_PASSWORD);
             var statement = conn.createStatement()) {
            statement.execute("DROP SCHEMA IF EXISTS " + SCHEMA + " CASCADE");
        }
    }

    @BeforeEach
    void resetClock() {
        clock.set(TODAY);
    }

    @Test
    void registrationLoginAndLogoutProtectDirectoryEndpoints() throws Exception {
        assertThat(request("GET", "/health", null, null, 200).get("status").asString()).isEqualTo("UP");
        assertThat(request("GET", "/entries", null, null, 401).get("message").asString()).contains("Войдите");
        JsonNode signup = register("  Account_Test ");
        String token = token(signup);
        assertThat(signup.get("user").get("username").asString()).isEqualTo("account_test");
        assertThat(signup.get("user").get("role").asString()).isEqualTo("STUDENT");
        assertThat(jdbc.sql("select password_hash from accounts where username = 'account_test'")
                .query(String.class).single()).hasSize(96).isNotEqualTo(PASSWORD);
        assertThat(jdbc.sql("""
                select s.token_hash from sessions s join accounts a on s.account_id = a.id
                where a.username = 'account_test'
                """).query(String.class).single()).hasSize(64).isNotEqualTo(token);
        request("POST", "/auth/register", null, credentials("ACCOUNT_TEST"), 409);
        JsonNode badPassword = request("POST", "/auth/login", null,
                Map.of("username", "account_test", "password", "wrong"), 401);
        assertThat(request("POST", "/auth/login", null, credentials("X" + (char) 0 + "Y"), 401))
                .isEqualTo(badPassword);
        String anotherToken = token(login(" AcCoUnT_TeSt "));
        request("POST", "/auth/logout", token, null, 204);
        request("GET", "/auth/me", token, null, 401);
        assertThat(request("GET", "/auth/me", anotherToken, null, 200).get("username").asString())
                .isEqualTo("account_test");
        clock.set(TODAY.plus(Duration.ofDays(7)));
        request("GET", "/auth/me", anotherToken, null, 401);
    }

    @Test
    void editorDraftCrudAndSearchCoverAllFieldsAndHideOtherEditorsDrafts() throws Exception {
        String admin = token(login("test_admin"));
        String editor = editor(admin, "crud_editor");
        String other = editor(admin, "crud_other");
        JsonNode first = create(editor, "  Научная библиотека  ", "LIBRARY",
                "Каталог доступен сотрудникам.", "Каталог, кабинет 215", "Сб 12:00–17:00");
        long firstId = first.get("id").asLong();
        assertThat(first.get("title").asString()).isEqualTo("Научная библиотека");
        assertThat(first.get("category").asString()).isEqualTo("LIBRARY");
        assertThat(first.get("status").asString()).isEqualTo("DRAFT");
        assertThat(first.get("createdAt").asString()).isEqualTo(TODAY.toString());
        assertThat(first.get("author").asString()).isEqualTo("crud_editor");
        assertThat(first.get("canEdit").asBoolean()).isTrue();
        assertThat(first.get("canDelete").asBoolean()).isTrue();
        assertThat(first.get("canChangeStatus").asBoolean()).isTrue();
        clock.set(TODAY.plus(Duration.ofMinutes(5)));
        long secondId = create(editor, "Вход в личный кабинет", "ACADEMIC",
                "Каталог. Вход по учётной записи.", "Главный корпус", "Пн–Сб 09:00–16:00").get("id").asLong();
        create(other, "Чужая карточка", "CAMPUS", "Каталог", "Спортзал", "Пн–Сб");
        String query = "/entries?q=" + encode("КАТАЛОГ");
        assertThat(request("GET", query, editor, null, 200).size()).isEqualTo(2);
        assertThat(request("GET", query + "&sort=title&direction=asc", editor, null, 200).get(0).get("id").asLong())
                .isEqualTo(secondId);
        assertThat(request("GET", query + "&sort=title&direction=desc", editor, null, 200).get(0).get("id").asLong())
                .isEqualTo(firstId);
        assertThat(request("GET", query + "&sort=category&direction=asc", editor, null, 200).get(0).get("id").asLong())
                .isEqualTo(secondId);
        assertThat(request("GET", query + "&sort=updatedAt&direction=desc", editor, null, 200).get(0).get("id").asLong())
                .isEqualTo(secondId);
        for (String term : new String[]{"НАУЧНАЯ", "доступен сотрудникам", "КАБИНЕТ 215", "СБ 12:00"}) {
            JsonNode result = request("GET", "/entries?q=" + encode(term), editor, null, 200);
            assertThat(result.size()).isEqualTo(1);
            assertThat(result.get(0).get("id").asLong()).isEqualTo(firstId);
        }
        assertThat(request("GET", "/entries?q=missing", editor, null, 200).isEmpty()).isTrue();
        request("GET", "/entries/" + firstId, other, null, 404);
        request("DELETE", "/entries/" + firstId, other, null, 404);
        request("GET", "/entries?sort=unsupported", editor, null, 400);
        request("GET", "/entries?direction=up", editor, null, 400);

        var payload = data("Карточка обновлена", "LIBRARY", "Подробности", "Новый корпус", "Пн–Пт");
        JsonNode updated = request("PUT", "/entries/" + firstId, editor, payload, 200);
        assertThat(updated.get("title").asString()).isEqualTo("Карточка обновлена");
        assertThat(updated.get("contact").asString()).isEqualTo("Новый корпус");
        assertThat(updated.get("hours").asString()).isEqualTo("Пн–Пт");
        assertThat(request("GET", "/entries/" + firstId, editor, null, 200).get("description").asString())
                .isEqualTo("Подробности");
        request("DELETE", "/entries/" + firstId, editor, null, 204);
        assertThat(request("GET", "/entries/" + firstId, editor, null, 404).get("message").asString())
                .contains("не найдена");
    }

    @Test
    void editorSubmitsAdminPublishesAndStudentSeesOnlyPublishedEntries() throws Exception {
        String admin = token(login("test_admin"));
        JsonNode registered = register("workflow_editor");
        String editor = token(registered);
        long editorId = registered.get("user").get("id").asLong();
        long adminId = request("GET", "/auth/me", admin, null, 200).get("id").asLong();
        String student = token(register("workflow_student"));
        var payload = data("Деканат", "ACADEMIC", "Выдача справок", "Каб. 45", "Пн–Пт 10:00–16:00");

        request("GET", "/users", editor, null, 403);
        request("PATCH", "/users/" + editorId + "/role", editor, Map.of("role", "ADMIN"), 403);
        request("PATCH", "/users/" + adminId + "/role", admin, Map.of("role", "STUDENT"), 409);
        assertThat(request("GET", "/users", admin, null, 200).toString()).contains("workflow_editor");
        request("PATCH", "/users/" + editorId + "/role", admin, Map.of("role", "EDITOR"), 200);
        assertThat(request("GET", "/auth/me", editor, null, 200).get("role").asString()).isEqualTo("EDITOR");

        request("POST", "/entries", student, payload, 403);
        long entryId = request("POST", "/entries", editor, payload, 201).get("id").asLong();
        String path = "/entries/" + entryId;
        request("GET", path, student, null, 404);
        request("PATCH", path + "/status", student, Map.of("status", "IN_REVIEW"), 404);
        request("PATCH", path + "/status", editor, Map.of("status", "PUBLISHED"), 403);
        request("PATCH", path + "/status", admin, Map.of("status", "PUBLISHED"), 409);
        assertThat(request("GET", "/entries?q=" + encode("ДЕКАНАТ"), student, null, 200).isEmpty()).isTrue();
        JsonNode studentStats = request("GET", "/statistics", student, null, 200);
        assertThat(studentStats.get("draftCount").asLong()).isZero();
        assertThat(studentStats.get("inReviewCount").asLong()).isZero();
        assertThat(studentStats.get("averageReviewMinutes").isNull()).isTrue();
        assertThat(request("GET", "/statistics", editor, null, 200).get("draftCount").asLong()).isEqualTo(1);

        clock.set(TODAY.plus(Duration.ofMinutes(15)));
        JsonNode submitted = request("PATCH", path + "/status", editor, Map.of("status", "IN_REVIEW"), 200);
        assertThat(submitted.get("status").asString()).isEqualTo("IN_REVIEW");
        assertThat(submitted.get("canEdit").asBoolean()).isFalse();
        assertThat(submitted.get("canDelete").asBoolean()).isFalse();
        assertThat(submitted.get("canChangeStatus").asBoolean()).isFalse();
        assertThat(request("GET", path, admin, null, 200).get("canChangeStatus").asBoolean()).isTrue();
        request("GET", path, student, null, 404);
        request("DELETE", path, editor, null, 403);
        request("PUT", path, editor, payload, 403);

        clock.set(TODAY.plus(Duration.ofMinutes(30)));
        JsonNode repeat = request("PATCH", path + "/status", editor, Map.of("status", "IN_REVIEW"), 200);
        assertThat(repeat.get("updatedAt").asString()).isEqualTo(submitted.get("updatedAt").asString());
        assertThat(request("PATCH", path + "/status", admin, Map.of("status", "PUBLISHED"), 200)
                .get("canChangeStatus").asBoolean()).isFalse();
        JsonNode studentEntry = request("GET", path, student, null, 200);
        assertThat(studentEntry.get("status").asString()).isEqualTo("PUBLISHED");
        assertThat(studentEntry.get("canEdit").asBoolean()).isFalse();
        assertThat(request("GET", "/entries?q=" + encode("ДЕКАНАТ"), student, null, 200).size()).isEqualTo(1);
        request("DELETE", path, student, null, 403);
        request("PATCH", path + "/status", admin, Map.of("status", "IN_REVIEW"), 409);
        JsonNode stats = request("GET", "/statistics", student, null, 200);
        assertThat(stats.get("userCount").asLong()).isGreaterThanOrEqualTo(3);
        assertThat(stats.get("entryCount").asLong()).isEqualTo(1);
        assertThat(stats.get("publishedCount").asLong()).isEqualTo(1);
        assertThat(stats.get("averageReviewMinutes").asDouble()).isEqualTo(15.0);
        request("PUT", path, admin, payload, 200);
        request("DELETE", path, admin, null, 204);
    }

    @Test
    void badInputsAreReportedAndUserTextRemainsJsonData() throws Exception {
        String auth = editor(token(login("test_admin")), "validation_editor");
        assertThat(request("POST", "/entries", auth, data(" ", "LIBRARY", "Описание", "Контакт", "Пн"), 400)
                .get("message").asString()).contains("название");
        request("POST", "/entries", auth, Map.of("title", "Назв.", "description", "Описание"), 400);
        request("POST", "/entries", auth, data("название", "UNKNOWN", "Описание", "Контакт", "Пн"), 400);
        request("POST", "/entries", auth, data("A".repeat(121), "LIBRARY", "Описание", "Контакт", "Пн"), 400);
        request("POST", "/entries", auth, data("X" + (char) 0 + "Y", "LIBRARY", "Описание", "Контакт", "Пн"), 400);
        request("GET", "/entries/not-a-number", auth, null, 400);
        request("GET", "/entries/1234567", auth, null, 404);
        assertThat(request("GET", "/entries", auth, null, 200).isEmpty()).isTrue();
        String markup = "<b>Проверка</b>";
        assertThat(create(auth, markup, "LIBRARY", "Обычный текст", "Кабинет", "Пн")
                .get("title").asString()).isEqualTo(markup);
        assertThat(request("GET", "/entries?q=" + encode("' % _"), auth, null, 200).isEmpty()).isTrue();
    }

    @Test
    void bootstrapPreservesRoleChangesWhenAnotherAdminExists() throws Exception {
        String original = token(login("test_admin"));
        long originalId = request("GET", "/auth/me", original, null, 200).get("id").asLong();
        JsonNode promoted = register("bootstrap_admin");
        String promotedToken = token(promoted);
        long promotedId = promoted.get("user").get("id").asLong();
        request("PATCH", "/users/" + promotedId + "/role", original, Map.of("role", "ADMIN"), 200);
        request("PATCH", "/users/" + originalId + "/role", promotedToken, Map.of("role", "STUDENT"), 200);
        try {
            bootstrap.afterSingletonsInstantiated();
            assertThat(request("GET", "/auth/me", original, null, 200).get("role").asString()).isEqualTo("STUDENT");
            request("GET", "/users", promotedToken, null, 200);
        } finally {
            request("PATCH", "/users/" + originalId + "/role", promotedToken, Map.of("role", "ADMIN"), 200);
        }
    }

    @Test
    void onlyOneConcurrentDemotionCommits() throws Exception {
        String original = token(login("test_admin"));
        JsonNode first = register("concurrent_admin_one");
        JsonNode second = register("concurrent_admin_two");
        long firstId = first.get("user").get("id").asLong();
        long secondId = second.get("user").get("id").asLong();
        request("PATCH", "/users/" + firstId + "/role", original, Map.of("role", "ADMIN"), 200);
        request("PATCH", "/users/" + secondId + "/role", original, Map.of("role", "ADMIN"), 200);

        var ready = new CountDownLatch(2);
        var start = new CountDownLatch(1);
        var executor = Executors.newFixedThreadPool(2);
        try {
            var firstResult = executor.submit(() -> demoteWhenReady(secondId, token(first), ready, start));
            var secondResult = executor.submit(() -> demoteWhenReady(firstId, token(second), ready, start));
            assertThat(ready.await(5, TimeUnit.SECONDS)).isTrue();
            start.countDown();
            assertThat(java.util.List.of(firstResult.get(15, TimeUnit.SECONDS), secondResult.get(15, TimeUnit.SECONDS)))
                    .containsExactlyInAnyOrder(200, 403);
        } finally {
            start.countDown();
            executor.shutdownNow();
        }
    }

    private int demoteWhenReady(long target, String token, CountDownLatch ready, CountDownLatch start) throws Exception {
        ready.countDown();
        assertThat(start.await(5, TimeUnit.SECONDS)).isTrue();
        return send("PATCH", "/users/" + target + "/role", token, Map.of("role", "STUDENT")).statusCode();
    }

    private JsonNode register(String username) throws Exception {
        return request("POST", "/auth/register", null, credentials(username), 201);
    }

    private JsonNode login(String username) throws Exception {
        return request("POST", "/auth/login", null, credentials(username), 200);
    }

    private String editor(String admin, String username) throws Exception {
        JsonNode registered = register(username);
        long id = registered.get("user").get("id").asLong();
        request("PATCH", "/users/" + id + "/role", admin, Map.of("role", "EDITOR"), 200);
        return token(registered);
    }

    private JsonNode create(String token, String title, String category, String description, String contact, String hours)
            throws Exception {
        return request("POST", "/entries", token, data(title, category, description, contact, hours), 201);
    }

    private Map<String, String> data(String title, String category, String description, String contact, String hours) {
        return Map.of("title", title, "category", category, "description", description, "contact", contact, "hours", hours);
    }

    private JsonNode request(String method, String path, String token, Map<String, String> body, int expectedStatus)
            throws Exception {
        var response = send(method, path, token, body);
        assertThat(response.statusCode()).as("%s %s response %s", method, path, response.body()).isEqualTo(expectedStatus);
        if (expectedStatus == 204) {
            return null;
        }
        assertThat(response.headers().firstValue("Content-Type")).hasValueSatisfying(type -> assertThat(type)
                .startsWith("application/json"));
        assertThat(response.headers().firstValue("X-Content-Type-Options")).contains("nosniff");
        return json.readTree(response.body());
    }

    private HttpResponse<String> send(String method, String path, String token, Map<String, String> body) throws Exception {
        String base = "http://127.0.0.1:" + environment.getProperty("local.server.port") + "/api/v1";
        var request = HttpRequest.newBuilder(URI.create(base + path)).timeout(Duration.ofSeconds(10));
        if (token != null) {
            request.header("Authorization", "Bearer " + token);
        }
        if (body != null) {
            request.header("Content-Type", "application/json");
        }
        request.method(method, body == null ? HttpRequest.BodyPublishers.noBody()
                : HttpRequest.BodyPublishers.ofString(json.writeValueAsString(body)));
        return client.send(request.build(), HttpResponse.BodyHandlers.ofString());
    }

    private Map<String, String> credentials(String username) {
        return Map.of("username", username, "password", PASSWORD);
    }

    private String token(JsonNode response) {
        return response.get("token").asString();
    }

    private String encode(String value) {
        return URLEncoder.encode(value, StandardCharsets.UTF_8);
    }

    @TestConfiguration
    static class FixedClock {
        @Bean
        @Primary
        TestClock testClock() {
            return new TestClock();
        }
    }

    static class TestClock extends Clock {
        private final AtomicReference<Instant> now;
        private final ZoneId zone;

        TestClock() {
            this(new AtomicReference<>(TODAY), ZoneOffset.UTC);
        }

        private TestClock(AtomicReference<Instant> now, ZoneId zone) {
            this.now = now;
            this.zone = zone;
        }

        void set(Instant next) {
            now.set(next);
        }

        @Override
        public ZoneId getZone() {
            return zone;
        }

        @Override
        public Clock withZone(ZoneId zone) {
            return new TestClock(now, zone);
        }

        @Override
        public Instant instant() {
            return now.get();
        }
    }
}
