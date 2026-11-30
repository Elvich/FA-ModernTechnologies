package ru.elvich.fa.university;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.HexFormat;
import java.util.Locale;
import java.util.Optional;
import java.util.regex.Pattern;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
class AuthService {
    private static final Pattern USERNAME = Pattern.compile("[a-z0-9][a-z0-9_.-]{2,39}");
    private static final Pattern TOKEN = Pattern.compile("[A-Za-z0-9_-]{43}");
    private static final Duration SESSION_LIFETIME = Duration.ofDays(7);

    private final AccountRepository accounts;
    private final LoginSessionRepository sessions;
    private final PasswordEncoder passwords;
    private final Clock clock;
    private final SecureRandom random = new SecureRandom();
    private final String dummyHash;

    AuthService(AccountRepository accounts, LoginSessionRepository sessions, PasswordEncoder passwords, Clock clock) {
        this.accounts = accounts;
        this.sessions = sessions;
        this.passwords = passwords;
        this.clock = clock;
        dummyHash = passwords.encode(newToken());
    }

    @Transactional
    AuthResponse register(Credentials credentials) {
        String username = validatedUsername(credentials.username());
        if (credentials.password().length() < 8) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Пароль должен содержать не менее 8 символов.");
        }
        Account account;
        try {
            account = accounts.saveAndFlush(new Account(username, passwords.encode(credentials.password()), Role.STUDENT));
        } catch (DataIntegrityViolationException error) {
            throw new ApiException(HttpStatus.CONFLICT, "Такое имя пользователя уже занято.");
        }
        return issueSession(account);
    }

    @Transactional
    AuthResponse login(Credentials credentials) {
        String username = normalizeUsername(credentials.username());
        Optional<Account> account = USERNAME.matcher(username).matches()
                ? accounts.findByUsername(username)
                : Optional.empty();
        String candidateHash = account.map(Account::passwordHash).orElse(dummyHash);
        if (!passwords.matches(credentials.password(), candidateHash) || account.isEmpty()) {
            throw new ApiException(HttpStatus.UNAUTHORIZED, "Неверное имя пользователя или пароль.");
        }
        return issueSession(account.orElseThrow());
    }

    @Transactional(readOnly = true)
    Optional<Access> authenticate(String token) {
        if (!TOKEN.matcher(token).matches()) {
            return Optional.empty();
        }
        return sessions.findActive(hash(token), clock.instant()).map(LoginSession::account).map(Access::from);
    }

    @Transactional
    void logout(String token) {
        sessions.revoke(hash(token));
    }

    private AuthResponse issueSession(Account account) {
        String token = newToken();
        Instant now = clock.instant();
        sessions.deleteExpired(now);
        sessions.save(new LoginSession(hash(token), account, now.plus(SESSION_LIFETIME)));
        return new AuthResponse(token, Access.from(account));
    }

    private String newToken() {
        byte[] bytes = new byte[32];
        random.nextBytes(bytes);
        return Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
    }

    private static String hash(String token) {
        try {
            byte[] bytes = MessageDigest.getInstance("SHA-256").digest(token.getBytes(StandardCharsets.US_ASCII));
            return HexFormat.of().formatHex(bytes);
        } catch (NoSuchAlgorithmException error) {
            throw new IllegalStateException("SHA-256 unavailable", error);
        }
    }

    static String validatedUsername(String raw) {
        String username = normalizeUsername(raw);
        if (!USERNAME.matcher(username).matches()) {
            throw new ApiException(HttpStatus.BAD_REQUEST,
                    "Имя пользователя должно содержать от 3 до 40 латинских букв, цифр или символов . _ - и начинаться с буквы или цифры.");
        }
        return username;
    }

    private static String normalizeUsername(String raw) {
        return raw.strip().toLowerCase(Locale.ROOT);
    }
}
