package ru.elvich.fa.university;

import jakarta.persistence.LockModeType;
import java.util.List;
import java.util.Optional;
import org.springframework.data.domain.Sort;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;

interface EntryRepository extends JpaRepository<Entry, Long> {
    @Query("""
            select e from Entry e join fetch e.author
            where (:all = true or e.status = ru.elvich.fa.university.EntryStatus.PUBLISHED
                    or (:own = true and e.author.id = :actorId))
                and (:term = '' or locate(:term, e.searchText) > 0)
            """)
    List<Entry> search(boolean all, boolean own, long actorId, String term, Sort sort);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select e from Entry e where e.id = :id")
    Optional<Entry> findForUpdate(long id);
}
