package ru.elvich.fa.university;

enum EntryStatus {
    DRAFT,
    IN_REVIEW,
    PUBLISHED;

    EntryStatus next() {
        return switch (this) {
            case DRAFT -> IN_REVIEW;
            case IN_REVIEW -> PUBLISHED;
            case PUBLISHED -> null;
        };
    }
}
