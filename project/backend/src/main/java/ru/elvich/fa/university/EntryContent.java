package ru.elvich.fa.university;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

record EntryContent(
        @NotBlank(message = "Введите название карточки.")
        @Size(max = 120, message = "Название должно содержать не более 120 символов.") String title,
        @NotNull(message = "Выберите категорию карточки.") EntryCategory category,
        @NotBlank(message = "Введите описание карточки.")
        @Size(max = 2000, message = "Описание должно содержать не более 2000 символов.") String description,
        @NotBlank(message = "Укажите контакт.")
        @Size(max = 200, message = "Контакт должен содержать не более 200 символов.") String contact,
        @NotBlank(message = "Укажите часы работы.")
        @Size(max = 160, message = "Часы работы должны содержать не более 160 символов.") String hours) {
}
