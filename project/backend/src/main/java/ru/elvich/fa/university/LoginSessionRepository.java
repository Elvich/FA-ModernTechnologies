package ru.elvich.fa.university;

import java.time.Instant;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;

interface LoginSessionRepository extends JpaRepository<LoginSession, String> {
    @Query("""
            select s from LoginSession s join fetch s.account
            where s.tokenHash = :tokenHash and s.expiresAt > :now
            """)
    Optional<LoginSession> findActive(String tokenHash, Instant now);

    @Modifying
    @Query("delete from LoginSession s where s.expiresAt <= :now")
    void deleteExpired(Instant now);

    @Modifying
    @Query("delete from LoginSession s where s.tokenHash = :tokenHash")
    void revoke(String tokenHash);
}
