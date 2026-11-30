package ru.elvich.fa.university;

import java.time.Clock;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Locale;
import org.springframework.data.domain.Sort;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import ru.elvich.fa.university.EntryController.EntryResponse;

@Service
@Transactional(readOnly = true)
class EntryService {
    private final EntryRepository entries;
    private final AccountRepository accounts;
    private final Clock clock;

    EntryService(EntryRepository entries, AccountRepository accounts, Clock clock) {
        this.entries = entries;
        this.accounts = accounts;
        this.clock = clock;
    }

    List<EntryResponse> list(Access access, String term, String field, String direction) {
        if (term.length() > 200) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Поисковый запрос должен содержать не более 200 символов.");
        }
        String property = switch (field) {
            case "updatedAt" -> "updatedAt";
            case "title" -> "sortTitle";
            case "category" -> "category";
            default -> throw new ApiException(HttpStatus.BAD_REQUEST, "Выберите допустимое поле сортировки.");
        };
        Sort.Direction order = switch (direction) {
            case "asc" -> Sort.Direction.ASC;
            case "desc" -> Sort.Direction.DESC;
            default -> throw new ApiException(HttpStatus.BAD_REQUEST, "Выберите допустимый порядок сортировки.");
        };
        String normalized = clean(term).toLowerCase(Locale.ROOT);
        return entries.search(access.role() == Role.ADMIN, access.role() == Role.EDITOR, access.id(),
                        normalized, Sort.by(order, property, "id")).stream()
                .map(entry -> response(access, entry)).toList();
    }

    EntryResponse get(Access access, long id) {
        Entry entry = entries.findById(id).orElseThrow(EntryService::missing);
        checkVisible(access, entry);
        return response(access, entry);
    }

    @Transactional
    EntryResponse create(Access access, EntryContent input) {
        if (access.role() == Role.STUDENT) {
            throw new ApiException(HttpStatus.FORBIDDEN, "Создавать карточки могут редакторы и администраторы.");
        }
        Entry entry = new Entry(accounts.getReferenceById(access.id()), clean(input), now());
        return response(access, entries.save(entry));
    }

    @Transactional
    EntryResponse edit(Access access, long id, EntryContent input) {
        Entry entry = forUpdate(access, id);
        if (!canEdit(access, entry)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "У вас нет права редактировать эту карточку.");
        }
        entry.edit(clean(input), now());
        return response(access, entry);
    }

    @Transactional
    void delete(Access access, long id) {
        Entry entry = forUpdate(access, id);
        if (!canEdit(access, entry)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "У вас нет права удалить эту карточку.");
        }
        entries.delete(entry);
    }

    @Transactional
    EntryResponse changeStatus(Access access, long id, EntryStatus status) {
        Entry entry = forUpdate(access, id);
        boolean editorCanSubmit = ownsAsEditor(access, entry) && status == EntryStatus.IN_REVIEW;
        if (access.role() != Role.ADMIN && !editorCanSubmit) {
            throw new ApiException(HttpStatus.FORBIDDEN, "У вас нет права изменить статус карточки.");
        }
        if (status == entry.status()) {
            return response(access, entry);
        }
        if (entry.status().next() != status) {
            throw new ApiException(HttpStatus.CONFLICT, "Выберите следующий статус карточки.");
        }
        entry.advance(status, now());
        return response(access, entry);
    }

    private Entry forUpdate(Access access, long id) {
        Entry entry = entries.findForUpdate(id).orElseThrow(EntryService::missing);
        checkVisible(access, entry);
        return entry;
    }

    private void checkVisible(Access access, Entry entry) {
        if (entry.status() != EntryStatus.PUBLISHED && access.role() != Role.ADMIN && !ownsAsEditor(access, entry)) {
            throw missing();
        }
    }

    private boolean ownsAsEditor(Access access, Entry entry) {
        return access.role() == Role.EDITOR && access.id() == entry.author().id();
    }

    private boolean canEdit(Access access, Entry entry) {
        return access.role() == Role.ADMIN || (ownsAsEditor(access, entry) && entry.status() == EntryStatus.DRAFT);
    }

    private EntryResponse response(Access access, Entry entry) {
        boolean canEdit = canEdit(access, entry);
        boolean canChangeStatus = entry.status().next() != null && (access.role() == Role.ADMIN || canEdit);
        return new EntryResponse(entry.id(), entry.title(), entry.category(), entry.description(), entry.contact(),
                entry.hours(), entry.status(), entry.author().username(), entry.createdAt(), entry.updatedAt(),
                canEdit, canEdit, canChangeStatus);
    }

    private Instant now() {
        return clock.instant().truncatedTo(ChronoUnit.MICROS);
    }

    private static ApiException missing() {
        return new ApiException(HttpStatus.NOT_FOUND, "Карточка не найдена.");
    }

    private static EntryContent clean(EntryContent input) {
        return new EntryContent(clean(input.title()), input.category(), clean(input.description()),
                clean(input.contact()), clean(input.hours()));
    }

    private static String clean(String value) {
        if (value.indexOf(0) >= 0) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Введённое значение содержит недопустимый символ.");
        }
        return value.strip();
    }
}
