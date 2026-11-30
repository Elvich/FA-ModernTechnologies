package ru.elvich.fa.university;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.Locale;

@Entity
@Table(name = "directory_entries")
class Entry {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "author_id", nullable = false)
    private Account author;

    @Column(nullable = false, length = 120)
    private String title;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 24)
    private EntryCategory category;

    @Column(nullable = false, length = 2000)
    private String description;

    @Column(nullable = false, length = 200)
    private String contact;

    @Column(nullable = false, length = 160)
    private String hours;

    @Column(nullable = false, length = 300)
    private String sortTitle;

    @Column(nullable = false, length = 7000)
    private String searchText;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 16)
    private EntryStatus status;

    @Column(nullable = false)
    private Instant createdAt;

    @Column(nullable = false)
    private Instant updatedAt;

    private Instant submittedAt;
    private Instant publishedAt;

    protected Entry() {
    }

    Entry(Account author, EntryContent input, Instant createdAt) {
        this.author = author;
        this.status = EntryStatus.DRAFT;
        this.createdAt = createdAt;
        edit(input, createdAt);
    }

    void edit(EntryContent input, Instant now) {
        this.title = input.title();
        this.category = input.category();
        this.description = input.description();
        this.contact = input.contact();
        this.hours = input.hours();
        this.sortTitle = title.toLowerCase(Locale.ROOT);
        this.searchText = String.join("\n", title, description, contact, hours).toLowerCase(Locale.ROOT);
        touch(now);
    }

    void advance(EntryStatus next, Instant now) {
        touch(now);
        if (next == EntryStatus.IN_REVIEW) {
            submittedAt = updatedAt;
        } else if (next == EntryStatus.PUBLISHED) {
            publishedAt = updatedAt;
        }
        status = next;
    }

    private void touch(Instant now) {
        if (updatedAt == null || now.isAfter(updatedAt)) {
            updatedAt = now;
        }
    }

    Long id() {
        return id;
    }

    Account author() {
        return author;
    }

    String title() {
        return title;
    }

    EntryCategory category() {
        return category;
    }

    String description() {
        return description;
    }

    String contact() {
        return contact;
    }

    String hours() {
        return hours;
    }

    EntryStatus status() {
        return status;
    }

    Instant createdAt() {
        return createdAt;
    }

    Instant updatedAt() {
        return updatedAt;
    }
}
