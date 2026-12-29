package com.tertiary.verify.e2e;

import com.tertiary.verify.data_model.model.entities.*;
import com.tertiary.verify.data_model.model.entities.enums.*;
import com.tertiary.verify.data_model.model.entities.lookup.*;
import javax.persistence.EntityManager;
import java.util.Date;
import java.util.concurrent.TimeUnit;

/** Read-only public-directory fixtures with every relevant visibility boundary. */
final class PublicReportFixtures {
  private PublicReportFixtures() {}

  static void seed(EntityManager em, Date now, User admin, User supervisor, InstitutionType type,
                   CourseType courseType, CourseLevel level, City city, Province province, User investigator) {
    Course course = Course.builder().description("E2E Public Course").courseType(courseType)
        .courseLevel(level).deleted(false).createDate(now).build();
    em.persist(course);
    long day = TimeUnit.DAYS.toMillis(1);
    String[] names = {"Approved", "Provisional", "Pending", "Rejected", "Updating", "Deleted", "Expired dates", "Future dates"};
    ApprovalStatusEnum[] statuses = {
        ApprovalStatusEnum.Approved, ApprovalStatusEnum.ProvisionalApproved, ApprovalStatusEnum.PendingApproval,
        ApprovalStatusEnum.Rejected, ApprovalStatusEnum.UpdateInProgress, ApprovalStatusEnum.Approved,
        ApprovalStatusEnum.Approved, ApprovalStatusEnum.Approved
    };
    for (int i = 0; i < names.length; i++) {
      Date start = new Date(now.getTime() + day * (i == 7 ? 5 : -30));
      Date end = new Date(now.getTime() + day * (i == 6 ? -5 : 30));
      Institution institution = Institution.builder().institutionName("E2E Public " + names[i])
          .knownAs("").institutionType(type).creatorUser(admin).supervisor(supervisor).approvedBy(supervisor)
          .email("public-college@example.invalid").accreditationNumber("E2E-PUBLIC-" + i)
          .contactNumber("0110000000").alternativeContactNumber("0710000000").status(statuses[i])
          .uuid("e2e-public-" + i).qrCode("E2E-PUBLIC-" + i).applyLink("")
          .accreditationStartDate(start).accreditationEndDate(end).deleted(i == 5).createDate(now).build();
      em.persist(institution);
      Address address = Address.builder().institution(institution).addressLine1("21 Public Test Road")
          .city(city).province(province).code("1234").createDate(now).build();
      em.persist(address);
      em.persist(InstitutionCourse.builder().institution(institution).course(course).createDate(now).build());
    }
    // Legacy report with a deleted flag must not be public, even with its valid reference.
    em.persist(ReportedInstitutions.builder().institutionName("E2E Deleted Report").knownAs("")
        .reportType(ReportTypeEnum.BogusInstitute).status(ReportedInstitutionsStatus.Submitted)
        .refNumber("E2E-DELETED-REFERENCE").investigator(investigator).reporterName("Synthetic")
        .reporterSurname("Reporter").reporterEmail("deleted-reporter@example.invalid")
        .reporterCell("0710000000").createDate(now).deleted(true).build());
  }
}
