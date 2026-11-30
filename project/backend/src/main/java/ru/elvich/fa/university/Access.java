package ru.elvich.fa.university;

record Access(long id, String username, Role role) {
    static Access from(Account account) {
        return new Access(account.id(), account.username(), account.role());
    }
}
