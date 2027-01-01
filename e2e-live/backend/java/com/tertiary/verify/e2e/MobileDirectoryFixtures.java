package com.tertiary.verify.e2e;

import com.tertiary.verify.data_model.model.entities.*;
import com.tertiary.verify.data_model.model.entities.enums.ApprovalStatusEnum;
import com.tertiary.verify.data_model.model.entities.lookup.*;
import java.util.ArrayList;
import java.util.Date;
import java.util.List;
import java.util.Locale;
import java.util.concurrent.TimeUnit;
import javax.persistence.EntityManager;

/**
 * Mobile-only directory for visual and volume regression testing.
 * Institutions, addresses, references and contact details are synthetic.
 * Geographic labels and common qualification titles resemble the SA directory,
 * but none of the records represents an actual accredited provider.
 */
final class MobileDirectoryFixtures {
  private MobileDirectoryFixtures() {}

  private static final String[][] REGIONS = {
    {"GP", "Gauteng", "Johannesburg", "2001"},
    {"WC", "Western Cape", "Cape Town", "8001"},
    {"KZN", "KwaZulu-Natal", "Durban", "4001"},
    {"EC", "Eastern Cape", "Gqeberha", "6001"},
    {"FS", "Free State", "Bloemfontein", "9301"},
    {"MP", "Mpumalanga", "Mbombela", "1201"},
    {"LP", "Limpopo", "Polokwane", "0700"},
    {"NW", "North West", "Mahikeng", "2745"},
    {"NC", "Northern Cape", "Kimberley", "8301"}
  };

  private static final String[] BRANDS = {
    "Asterbridge Business College",
    "Bramblehaven Learning Institute",
    "Cedarwell School of Technology",
    "Dovestone Digital Academy",
    "Elmspire College of Engineering",
    "Fernwick Technical Institute",
    "Glenorchard Education College",
    "Hartspring Hospitality Academy",
    "Ivorycrest Agricultural Institute",
    "Juniperfield Community College",
    "Kestrelmere Training Centre",
    "Larkshore Career Institute"
  };

  private static final String[] SUBJECTS = {
    "Accounting", "Business Management",
    "Human Resource Management", "Office Administration",
    "Logistics and Supply Chain Management", "Public Management",
    "Marketing Management", "Financial Management",
    "Information Technology", "Software Development",
    "Cybersecurity", "Data Analytics",
    "Electrical Engineering", "Mechanical Engineering",
    "Civil Engineering", "Project Management",
    "Early Childhood Development", "Education Support",
    "Hospitality Management", "Tourism Management",
    "Agriculture", "Environmental Management",
    "Community Development", "Health Services Management"
  };

  static void seed(EntityManager em, Date now, User admin, User supervisor, Province gauteng, String applyBaseUrl) {
    if (!applyBaseUrl.matches("http://127\\.0\\.0\\.1:[0-9]{1,5}")) {
      throw new IllegalStateException("Demo application must use isolated loopback URL");
    }
    List<InstitutionType> institutionTypes = new ArrayList<>();
    for (String name : new String[]{
      "Private Higher Education Institution", "Independent Training College", "Private Technical College"
    }) {
      InstitutionType type = InstitutionType.builder().description(name).deleted(false).createDate(now).build();
      em.persist(type);
      institutionTypes.add(type);
    }

    String[] qualifications = {"Higher Certificate", "Diploma", "Advanced Diploma"};
    List<CourseType> courseTypes = new ArrayList<>();
    List<CourseLevel> courseLevels = new ArrayList<>();
    for (int k = 0; k < qualifications.length; k++) {
      CourseType courseType = CourseType.builder().description(qualifications[k])
          .deleted(false).createDate(now).build();
      CourseLevel courseLevel = CourseLevel.builder().description("NQF Level " + (k + 5))
          .deleted(false).createDate(now).build();
      em.persist(courseType);
      em.persist(courseLevel);
      courseTypes.add(courseType);
      courseLevels.add(courseLevel);
    }
    List<Course> courses = new ArrayList<>();
    for (String subject : SUBJECTS) {
      for (int k = 0; k < qualifications.length; k++) {
        Course course = Course.builder()
            .code(String.format(Locale.ROOT, "MD-%03d", courses.size() + 1))
            .description(qualifications[k] + " in " + subject)
            .courseType(courseTypes.get(k)).courseLevel(courseLevels.get(k))
            .deleted(false).createDate(now).build();
        em.persist(course);
        courses.add(course);
      }
    }

    // Dedicated high-volume qualification: exactly 50 eligible institutions
    // across all nine provinces, without changing existing six-course fixtures.
    Course popularCourse = Course.builder().code("MD-073")
        .description("Diploma in Business Administration (Demo)")
        .courseType(courseTypes.get(1)).courseLevel(courseLevels.get(1))
        .deleted(false).createDate(now).build();
    em.persist(popularCourse);

    long day = TimeUnit.DAYS.toMillis(1);
    for (int r = 0; r < REGIONS.length; r++) {
      String[] region = REGIONS[r];
      Province province = gauteng;
      if (r != 0) {
        province = Province.builder().description(region[1]).code(region[0]).deleted(false).createDate(now).build();
        em.persist(province);
      }
      City city = City.builder().description(region[2]).province(province).deleted(false).createDate(now).build();
      em.persist(city);
      for (int j = 0; j < BRANDS.length; j++) {
        int serial = r * BRANDS.length + j + 1;
        String ref = String.format(Locale.ROOT, "DEMO-%s-%02d", region[0], j + 1);
        boolean demoApply = r == 0 && j == 0;
        boolean pending = j == 10;
        boolean expired = j == 11;
        ApprovalStatusEnum status = pending ? ApprovalStatusEnum.PendingApproval :
            j == 8 ? ApprovalStatusEnum.ProvisionalApproved : ApprovalStatusEnum.Approved;
        Date start = new Date(now.getTime() - day * (365 + serial));
        Date end = new Date(now.getTime() + day * (expired ? -30 : 365 + serial));

        Institution institution = Institution.builder()
            .institutionName(BRANDS[j] + " - " + region[2] + " (Demo)")
            .knownAs(BRANDS[j].split(" ")[0] + " " + region[0])
            .institutionType(institutionTypes.get(j % institutionTypes.size()))
            .creatorUser(admin).supervisor(supervisor).approvedBy(pending ? null : supervisor)
            .email(String.format(Locale.ROOT, "demo-admissions-%03d@example.invalid", serial))
            .accreditationNumber(ref).contactNumber("0000000000").alternativeContactNumber("0000000000")
            .status(status).uuid("mobile-directory-" + ref).qrCode(ref)
            .prioritize(demoApply).applyLink(demoApply ? applyBaseUrl + "/demo-apply" : "")
            .accreditationStartDate(start).accreditationEndDate(end)
            .deleted(false).createDate(now).build();
        em.persist(institution);

        Address main = Address.builder().institution(institution)
            .addressLine1((serial + 10) + " Demo Campus Avenue").addressLine2("Main Campus")
            .city(city).province(province).code(region[3]).createDate(now).build();
        em.persist(main);

        Address annex = null;
        if (serial % 4 == 1) {
          annex = Address.builder().institution(institution)
              .addressLine1((serial + 50) + " Demo Learning Drive").addressLine2("Skills Centre")
              .city(city).province(province).code(region[3]).createDate(now).build();
          em.persist(annex);
        }

        // Six providers in the first five regions, five in the other four:
        // 50 distinct current institutions including provisional approvals.
        if (j < (r < 5 ? 5 : 4) || j == 8) {
          InstitutionCourse longListOffering = InstitutionCourse.builder()
              .institution(institution).course(popularCourse).createDate(now).build();
          em.persist(longListOffering);
          em.persist(InstCourseAddress.builder().institutionCourse(longListOffering)
              .address(main).createDate(now).build());
        }

        // A rotating six-course offering ensures every one of the original 72 titles is
        // linked to multiple currently accredited providers.
        int courseOffset = ((r * 10 + j) * 6) % courses.size();
        for (int k = 0; k < 6; k++) {
          InstitutionCourse offering = InstitutionCourse.builder().institution(institution)
              .course(courses.get((courseOffset + k) % courses.size())).createDate(now).build();
          em.persist(offering);
          em.persist(InstCourseAddress.builder().institutionCourse(offering).address(main).createDate(now).build());
          if (annex != null && k < 2) {
            em.persist(InstCourseAddress.builder().institutionCourse(offering).address(annex).createDate(now).build());
          }
        }
      }
    }
  }
}

