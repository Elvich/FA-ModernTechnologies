package ru.elvich.fa.university;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import java.util.List;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/users")
class UserController {
    private final UserService users;

    UserController(UserService users) {
        this.users = users;
    }

    @GetMapping
    List<Access> list() {
        return users.list();
    }

    @PatchMapping("/{id}/role")
    Access changeRole(@AuthenticationPrincipal Access access, @PathVariable long id, @Valid @RequestBody RoleInput input) {
        return users.changeRole(access, id, input.role());
    }

    record RoleInput(@NotNull(message = "Выберите роль пользователя.") Role role) {
    }
}
