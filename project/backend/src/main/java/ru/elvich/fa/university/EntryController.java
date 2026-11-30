package ru.elvich.fa.university;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import java.time.Instant;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/entries")
class EntryController {
    private final EntryService entries;

    EntryController(EntryService entries) {
        this.entries = entries;
    }

    @GetMapping
    List<EntryResponse> list(@AuthenticationPrincipal Access access,
                             @RequestParam(defaultValue = "") String q,
                             @RequestParam(defaultValue = "updatedAt") String sort,
                             @RequestParam(defaultValue = "desc") String direction) {
        return entries.list(access, q, sort, direction);
    }

    @GetMapping("/{id}")
    EntryResponse get(@AuthenticationPrincipal Access access, @PathVariable long id) {
        return entries.get(access, id);
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    EntryResponse create(@AuthenticationPrincipal Access access, @Valid @RequestBody EntryContent input) {
        return entries.create(access, input);
    }

    @PutMapping("/{id}")
    EntryResponse edit(@AuthenticationPrincipal Access access, @PathVariable long id,
                       @Valid @RequestBody EntryContent input) {
        return entries.edit(access, id, input);
    }

    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void delete(@AuthenticationPrincipal Access access, @PathVariable long id) {
        entries.delete(access, id);
    }

    @PatchMapping("/{id}/status")
    EntryResponse changeStatus(@AuthenticationPrincipal Access access, @PathVariable long id,
                                @Valid @RequestBody StatusInput input) {
        return entries.changeStatus(access, id, input.status());
    }

    record StatusInput(@NotNull(message = "Выберите статус карточки.") EntryStatus status) {
    }

    record EntryResponse(long id, String title, EntryCategory category, String description, String contact, String hours,
                         EntryStatus status, String author, Instant createdAt, Instant updatedAt, boolean canEdit,
                         boolean canDelete, boolean canChangeStatus) {
    }
}
