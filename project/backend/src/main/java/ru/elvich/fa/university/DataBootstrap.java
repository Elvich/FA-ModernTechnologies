package ru.elvich.fa.university;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import org.springframework.beans.factory.SmartInitializingSingleton;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

@Component
class DataBootstrap implements SmartInitializingSingleton {
    private static final String DEMO_PASSWORD = "University2026!";

    private final JdbcClient jdbc;
    private final AccountRepository accounts;
    private final EntryRepository entries;
    private final PasswordEncoder passwords;
    private final Clock clock;
    private final boolean demo;
    private final String adminUsername;
    private final String adminPassword;

    DataBootstrap(JdbcClient jdbc, AccountRepository accounts, EntryRepository entries, PasswordEncoder passwords,
                  Clock clock, @Value("${app.demo}") boolean demo, @Value("${app.admin-username}") String adminUsername,
                  @Value("${app.admin-password}") String adminPassword) {
        this.jdbc = jdbc;
        this.accounts = accounts;
        this.entries = entries;
        this.passwords = passwords;
        this.clock = clock;
        this.demo = demo;
        this.adminUsername = adminUsername;
        this.adminPassword = adminPassword;
    }

    @Override
    @Transactional
    public void afterSingletonsInstantiated() {
        if (!demo && adminUsername.isBlank() && adminPassword.isBlank()) {
            return;
        }
        boolean seeded = jdbc.sql("select demo_seeded from access_control where id = 1 for update")
                .query(Boolean.class).single();
        if (demo && !seeded) {
            seedDemo();
            jdbc.sql("update access_control set demo_seeded = true where id = 1").update();
        }
        if (!adminUsername.isBlank() || !adminPassword.isBlank()) {
            ensureAdmin();
        }
    }

    private void ensureAdmin() {
        if (adminUsername.isBlank() || adminPassword.isBlank()
                || adminPassword.length() < 12 || adminPassword.length() > 128) {
            throw new IllegalStateException("Set APP_ADMIN_USERNAME and an APP_ADMIN_PASSWORD of 12–128 characters.");
        }
        String username = AuthService.validatedUsername(adminUsername);
        if (accounts.existsByRole(Role.ADMIN)) {
            return;
        }
        if (accounts.findByUsername(username).isPresent()) {
            throw new IllegalStateException("APP_ADMIN_USERNAME is already registered without the ADMIN role.");
        }
        accounts.save(new Account(username, passwords.encode(adminPassword), Role.ADMIN));
    }

    private void seedDemo() {
        demoAccount("demo_student", Role.STUDENT);
        Account editor = demoAccount("demo_editor", Role.EDITOR);
        Account admin = demoAccount("demo_admin", Role.ADMIN);

        Instant now = clock.instant();
        Entry admissions = published(admin, new EntryContent("Приёмная комиссия", EntryCategory.ADMISSIONS,
                "Поможет выбрать программу, уточнить сроки и узнать, какие документы нужны для поступления.",
                "Главный корпус, каб. 101 · admissions@university.example", "Пн–Пт 09:00–18:00"),
                now.minus(Duration.ofDays(2)), 34);
        Entry library = published(admin, new EntryContent("Научная библиотека", EntryCategory.LIBRARY,
                "В библиотеке можно получить учебники, оформить читательский билет и поработать в читальном зале.",
                "Корпус Б, 1-й этаж · library@university.example", "Пн–Сб 10:00–19:00"),
                now.minus(Duration.ofDays(4)), 22);
        Entry academics = published(editor, new EntryContent("Учебный офис", EntryCategory.ACADEMIC,
                "Выдаёт справки об обучении и консультирует по расписанию, сессии и академическому отпуску.",
                "Главный корпус, каб. 214 · study@university.example", "Пн–Пт 10:00–17:00"),
                now.minus(Duration.ofDays(6)), 64);
        Entry draft = new Entry(editor, new EntryContent("Университетский спорткомплекс", EntryCategory.CAMPUS,
                "В спорткомплексе работают тренажёрный зал и студенческие секции. Для записи нужен студенческий билет.",
                "Спортивный корпус, каб. 12 · sport@university.example", "Пн–Сб 08:00–21:00"),
                now.minus(Duration.ofHours(5)));
        Entry review = new Entry(editor, new EntryContent("Центр карьеры", EntryCategory.STUDENT_SERVICES,
                "Проводит карьерные консультации, помогает с резюме и публикует предложения о стажировках.",
                "Корпус В, каб. 302 · career@university.example", "Пн–Пт 10:00–16:00"),
                now.minus(Duration.ofHours(8)));
        review.advance(EntryStatus.IN_REVIEW, now.minus(Duration.ofHours(1)));
        entries.saveAll(List.of(admissions, library, academics, draft, review));
    }

    private Entry published(Account account, EntryContent input, Instant createdAt, long reviewMinutes) {
        Entry entry = new Entry(account, input, createdAt);
        Instant submittedAt = createdAt.plus(Duration.ofMinutes(10));
        entry.advance(EntryStatus.IN_REVIEW, submittedAt);
        entry.advance(EntryStatus.PUBLISHED, submittedAt.plus(Duration.ofMinutes(reviewMinutes)));
        return entry;
    }

    private Account demoAccount(String username, Role role) {
        if (accounts.findByUsername(username).isPresent()) {
            throw new IllegalStateException("Demo accounts can only be seeded before demo usernames are registered.");
        }
        return accounts.save(new Account(username, passwords.encode(DEMO_PASSWORD), role));
    }
}
