package com.tertiary.verify.e2e;

import java.time.LocalDate;
import java.time.ZoneId;
import java.util.Date;
import javax.persistence.EntityManager;
import com.tertiary.verify.data_model.model.entities.Institution;
import com.tertiary.verify.data_model.model.entities.User;
import com.tertiary.verify.data_model.model.entities.enums.ApprovalStatusEnum;
import com.tertiary.verify.data_model.model.entities.lookup.InstitutionType;
import com.tertiary.verify.scheduler.ScheduledTasks;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Profile;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RestController;

/** Synthetic test-only fixtures and deterministic invocation of the production daily job. */
@RestController
@Profile("e2e")
public class InstitutionExpiryFixture {
    private final ScheduledTasks scheduledTasks;
    private final String runId;

    public InstitutionExpiryFixture(ScheduledTasks scheduledTasks,
                                    @Value("${TV_E2E_RUN_ID}") String runId) {
        this.scheduledTasks = scheduledTasks;
        this.runId = runId;
    }

    @PreAuthorize("hasRole('ADMIN')")
    @PostMapping("/api/test/e2e-accreditation-expiry")
    public ResponseEntity<?> runExpiry(@RequestHeader("X-E2E-Run") String marker) {
        if (!runId.equals(marker)) return ResponseEntity.badRequest().build();
        scheduledTasks.scheduleTaskWithCronExpression();
        return ResponseEntity.ok().build();
    }

    public static void seed(EntityManager em, User creator, User supervisor, InstitutionType type, Date now) {
        ZoneId zone = ZoneId.of("Africa/Johannesburg");
        LocalDate today = LocalDate.now(zone);
        add(em, creator, supervisor, type, now, "past", ApprovalStatusEnum.Approved,
                today.minusYears(5), today.minusDays(1), zone);
        add(em, creator, supervisor, type, now, "today", ApprovalStatusEnum.Approved,
                today.minusYears(5), today, zone);
        add(em, creator, supervisor, type, now, "pending", ApprovalStatusEnum.PendingApproval,
                today.minusYears(6), today.minusDays(1), zone);
        add(em, creator, supervisor, type, now, "rejected", ApprovalStatusEnum.Rejected,
                today.minusYears(6), today.minusDays(1), zone);
        add(em, creator, supervisor, type, now, "future", ApprovalStatusEnum.ProvisionalApproved,
                today.plusDays(1), today.plusYears(5), zone);
    }

    private static void add(EntityManager em, User creator, User supervisor, InstitutionType type, Date now,
                            String scenario, ApprovalStatusEnum status, LocalDate start, LocalDate end, ZoneId zone) {
        String marker = "e2e-expiry-" + scenario;
        em.persist(Institution.builder().institutionName("E2E Expiry " + scenario).knownAs("")
                .creatorUser(creator).supervisor(supervisor).approvedBy(supervisor).institutionType(type)
                .email(marker + "@example.invalid").contactNumber("0110000000").alternativeContactNumber("0710000000")
                .accreditationNumber(marker).uuid(marker).qrCode(marker).status(status).applyLink("")
                .accreditationStartDate(Date.from(start.atStartOfDay(zone).toInstant()))
                .accreditationEndDate(Date.from(end.atStartOfDay(zone).toInstant()))
                .statusUpdatedByScheduler(false).deleted(false).createDate(now).build());
    }
}
