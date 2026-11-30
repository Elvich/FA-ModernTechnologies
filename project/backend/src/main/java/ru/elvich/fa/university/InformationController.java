package ru.elvich.fa.university;

import java.math.BigDecimal;
import java.util.Map;
import org.springframework.dao.DataAccessException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1")
class InformationController {
    private final JdbcClient jdbc;

    InformationController(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    @GetMapping("/health")
    Map<String, String> health() {
        try {
            jdbc.sql("select 1").query(Integer.class).single();
        } catch (DataAccessException error) {
            throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "Сервер не может подключиться к базе данных.");
        }
        return Map.of("status", "UP");
    }

    @GetMapping("/statistics")
    Statistics statistics(@AuthenticationPrincipal Access access) {
        return jdbc.sql("""
                select (select count(*) from accounts) as users,
                       count(*) as entries,
                       round(avg(extract(epoch from (published_at - submitted_at)) / 60), 2) as average_review_minutes,
                       count(*) filter (where status = 'DRAFT') as drafts,
                       count(*) filter (where status = 'IN_REVIEW') as in_review,
                       count(*) filter (where status = 'PUBLISHED') as published
                from directory_entries
                where (:all or status = 'PUBLISHED' or (:own and author_id = :actor))
                """)
                .param("all", access.role() == Role.ADMIN)
                .param("own", access.role() == Role.EDITOR)
                .param("actor", access.id())
                .query((row, index) -> new Statistics(row.getLong("users"), row.getLong("entries"),
                        row.getBigDecimal("average_review_minutes"), row.getLong("drafts"),
                        row.getLong("in_review"), row.getLong("published")))
                .single();
    }

    record Statistics(long userCount, long entryCount, BigDecimal averageReviewMinutes, long draftCount,
                      long inReviewCount, long publishedCount) {
    }
}
