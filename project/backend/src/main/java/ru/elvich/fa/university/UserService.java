package ru.elvich.fa.university;

import java.util.List;
import org.springframework.data.domain.Sort;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
class UserService {
    private final AccountRepository accounts;
    private final JdbcClient jdbc;

    UserService(AccountRepository accounts, JdbcClient jdbc) {
        this.accounts = accounts;
        this.jdbc = jdbc;
    }

    @Transactional(readOnly = true)
    List<Access> list() {
        return accounts.findAll(Sort.by("username")).stream().map(Access::from).toList();
    }

    @Transactional
    Access changeRole(Access access, long id, Role role) {
        // Serialize role changes so two administrators cannot demote each other concurrently.
        jdbc.sql("select id from access_control where id = 1 for update").query(Integer.class).single();
        Account actor = accounts.findById(access.id())
                .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "У вас нет права менять роли."));
        if (actor.role() != Role.ADMIN) {
            throw new ApiException(HttpStatus.FORBIDDEN, "У вас нет права менять роли.");
        }
        if (access.id() == id && role != Role.ADMIN) {
            throw new ApiException(HttpStatus.CONFLICT, "Администратор не может изменить свою роль.");
        }
        Account account = accounts.findById(id)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Пользователь не найден."));
        account.setRole(role);
        return Access.from(account);
    }
}
