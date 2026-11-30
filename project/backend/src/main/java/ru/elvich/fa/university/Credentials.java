package ru.elvich.fa.university;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

record Credentials(
        @NotBlank(message = "Введите имя пользователя.")
        @Size(max = 100, message = "Имя пользователя слишком длинное.") String username,
        @NotBlank(message = "Введите пароль.")
        @Size(max = 128, message = "Пароль слишком длинный.") String password) {
}
