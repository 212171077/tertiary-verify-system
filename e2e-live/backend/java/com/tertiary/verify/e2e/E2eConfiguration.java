package com.tertiary.verify.e2e;

import java.util.*;
import javax.persistence.EntityManager;
import javax.persistence.PersistenceContext;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.beans.factory.SmartInitializingSingleton;
import org.springframework.cache.CacheManager;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Profile;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.mail.javamail.JavaMailSenderImpl;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;
import com.tertiary.verify.data_model.model.entities.*;
import com.tertiary.verify.data_model.model.entities.enums.*;
import com.tertiary.verify.data_model.model.entities.lookup.*;

@Configuration
@Profile("e2e")
public class E2eConfiguration {
  @PersistenceContext private EntityManager em;
  private final Date now = new Date();
  @Value("${TV_E2E_MOBILE_DIRECTORY_FIXTURES:false}") private boolean mobileDirectoryFixtures;
  @Value("${TV_E2E_MOBILE_APPLY_BASE_URL:http://127.0.0.1:4311}") private String mobileApplyBaseUrl;

  @Bean public JavaMailSender e2eMailSender(
      @Value("${TV_E2E_SMTP_HOST:mailpit}") String host,
      @Value("${TV_E2E_SMTP_PORT:1025}") int port) {
    JavaMailSenderImpl sender = new JavaMailSenderImpl();
    sender.setHost(host);
    sender.setPort(port);
    Properties p = new Properties();
    p.put("mail.smtp.auth", "false");
    p.put("mail.smtp.starttls.enable", "false");
    p.put("mail.smtp.connectiontimeout", "5000");
    p.put("mail.smtp.timeout", "5000");
    sender.setJavaMailProperties(p);
    return sender;
  }

  @Bean public SmartInitializingSingleton e2eSeed(
      JdbcTemplate jdbc, TransactionTemplate transaction, PasswordEncoder encoder,
      CacheManager cache, E2eReady ready) {
    return () -> {
      // The app uses config codes longer than the JPA mapping (length 10).
      // Widen only this test-generated column before seeding.
      jdbc.execute("ALTER TABLE app_config MODIFY code VARCHAR(100)");
      // Hibernate sees both the User many-to-many join and the explicit UserRole
      // entity, and can assign IDENTITY to user_id instead of id on generated DDL.
      // Match the UserRole entity's intended production shape in the empty test schema.
      jdbc.execute("DROP TABLE user_roles");
      jdbc.execute("CREATE TABLE user_roles (id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY, "
          + "user_id BIGINT NOT NULL, role_id BIGINT NOT NULL, create_date DATETIME, last_update_date DATETIME, "
          + "UNIQUE (user_id, role_id), FOREIGN KEY (user_id) REFERENCES users(id), "
          + "FOREIGN KEY (role_id) REFERENCES roles(id))");
      transaction.execute(status -> {
        seed(encoder);
        em.flush();
        return null;
      });
      cache.getCacheNames().forEach(name -> { if (cache.getCache(name) != null) cache.getCache(name).clear(); });
      ready.markReady();
    };
  }

  private void seed(PasswordEncoder encoder) {
    Title title = Title.builder().description("Test Title").code("TT").deleted(false).createDate(now).build();
    Gender gender = Gender.builder().genderName("Female").code("F").deleted(false).createDate(now).build();
    Province province = Province.builder().description("Test Province").code("TP").deleted(false).createDate(now).build();
    em.persist(title); em.persist(gender); em.persist(Gender.builder().genderName("Male").code("M").deleted(false).createDate(now).build()); em.persist(province);
    Province gauteng = Province.builder().description("Gauteng").code("GP").deleted(false).createDate(now).build();
    em.persist(gauteng);
    City city = City.builder().description("Test City").province(province).deleted(false).createDate(now).build();
    InstitutionType type = InstitutionType.builder().description("Test College").deleted(false).createDate(now).build();
    CourseType courseType = CourseType.builder().description("Test Course Type").deleted(false).createDate(now).build();
    CourseLevel level = CourseLevel.builder().description("Test Level").deleted(false).createDate(now).build();
    em.persist(city); em.persist(type); em.persist(courseType); em.persist(level);
    Course sampleCourse = Course.builder().description("Test Computing").courseType(courseType).courseLevel(level).deleted(false).createDate(now).build();
    em.persist(sampleCourse);
    em.persist(Event.builder().title("E2E Open Day").description("Synthetic event").subTitle("Open day").location("Test City").imageUrl("profile.png").dateAndTime(now).active(true).deleted(false).createDate(now).build());
    em.persist(Faculty.builder().description("E2E Faculty").code("E2EFAC").deleted(false).createDate(now).build());
    em.persist(RejectReason.builder().description("Test missing documents").detailInfo("Documentation required").deleted(false).createDate(now).build());
    Map<ERole,Role> roles = new EnumMap<>(ERole.class);
    for (ERole role : ERole.values()) {
      Role r = Role.builder().name(role).description(role.name()).createdDate(now).build();
      em.persist(r); roles.put(role, r);
    }
    User admin = user("admin", "Admin", "9001010000010", title, gender, roles, ERole.ROLE_ADMIN, encoder, false);
    User supervisor = user("supervisor", "Supervisor", "9001010000020", title, gender, roles, ERole.ROLE_SPVS, encoder, false);
    User investigator = user("investigator", "Investigator", "9001010000030", title, gender, roles, ERole.ROLE_INV, encoder, false);
    User otherInvestigator = user("other-investigator", "Other Investigator", "9001010000130", title, gender, roles, ERole.ROLE_INV, encoder, false);
    user("worker", "Worker", "9001010000040", title, gender, roles, null, encoder, false);
    user("reset-desktop", "ResetDesktop", "9001010000050", title, gender, roles, null, encoder, false);
    user("reset-mobile", "ResetMobile", "9001010000060", title, gender, roles, null, encoder, false);
    user("first-desktop", "FirstDesktop", "9001010000070", title, gender, roles, null, encoder, true);
    user("first-mobile", "FirstMobile", "9001010000080", title, gender, roles, null, encoder, true);
    em.persist(Institution.builder().institutionName("E2E Seed College").knownAs("").institutionType(type)
        .creatorUser(admin).supervisor(supervisor).approvedBy(supervisor).email("seed-college@example.invalid")
        .accreditationNumber("E2E-SEED").contactNumber("0110000000").alternativeContactNumber("0710000000")
        .status(ApprovalStatusEnum.Approved).uuid("e2e-seed-college").qrCode("E2E-SEED").applyLink("")
        .deleted(false).createDate(now).build());
    // A read-only visual-review fixture; independent of the order in which workflow tests run.
    Institution gallery = Institution.builder().institutionName("E2E Gallery College").knownAs("")
        .institutionType(type).creatorUser(admin).supervisor(supervisor).email("gallery@example.invalid")
        .accreditationNumber("E2E-GALLERY").contactNumber("0110000000").alternativeContactNumber("0710000000")
        .status(ApprovalStatusEnum.PendingApproval).uuid("e2e-gallery-pending").qrCode("E2E-GALLERY").applyLink("")
        .deleted(false).createDate(now).build();
    em.persist(gallery);
    Address galleryCampus = Address.builder().institution(gallery).addressLine1("12 Gallery Road").addressLine2("Main Campus")
        .city(city).province(province).code("1234").createDate(now).build();
    em.persist(galleryCampus);
    InstitutionCourse galleryCourse = InstitutionCourse.builder().institution(gallery).course(sampleCourse).createDate(now).build();
    em.persist(galleryCourse);
    em.persist(InstCourseAddress.builder().institutionCourse(galleryCourse).address(galleryCampus).createDate(now).build());
    InstitutionExpiryFixture.seed(em, admin, supervisor, type, now);
    for (String project : Arrays.asList("desktop", "mobile")) {
      for (boolean prioritized : Arrays.asList(false, true)) {
        String action = prioritized ? "deprioritise" : "prioritise";
        String ref = "e2e-"+project+"-"+action;
        em.persist(Institution.builder().institutionName("E2E Priority "+project+" "+action).knownAs("").institutionType(type)
            .creatorUser(admin).supervisor(supervisor).approvedBy(supervisor).email("priority@example.invalid")
            .accreditationNumber(ref).contactNumber("0110000000").alternativeContactNumber("0710000000")
            .status(ApprovalStatusEnum.Approved).uuid(ref).qrCode(ref).applyLink("").prioritize(prioritized)
            .deleted(false).createDate(now).build());
      }
      user("profile-"+project, "Profile", project.equals("desktop") ? "9001010000090":"9001010000100", title, gender, roles, null, encoder, false);
      user("role-"+project, "Role"+project, project.equals("desktop") ? "9001010000110":"9001010000120", title, gender, roles, null, encoder, false);
      Address address = Address.builder().addressLine1("10 Test Road").addressLine2("Test Campus").city(city)
          .province(province).code("1234").createDate(now).build();
      em.persist(address);
      em.persist(ReportedInstitutions.builder().institutionName("E2E Other Report "+project).knownAs("")
          .reportType(ReportTypeEnum.BogusInstitute).status(ReportedInstitutionsStatus.Submitted)
          .address(address).refNumber("E2E-OTHER-"+project).investigator(otherInvestigator).reporterName("Synthetic")
          .reporterSurname("Reporter").reporterEmail("other-reporter@example.invalid")
          .reporterCell("0710000000").createDate(now).deleted(false).build());
      em.persist(ReportedInstitutions.builder().institutionName("E2E Closed Report "+project).knownAs("")
          .reportType(ReportTypeEnum.BogusInstitute).status(ReportedInstitutionsStatus.Closed)
          .address(address).refNumber("E2E-CLOSED-"+project).investigator(investigator).reporterName("Synthetic")
          .reporterSurname("Reporter").reporterEmail("closed-reporter@example.invalid")
          .reporterCell("0710000000").createDate(now).deleted(false).build());
      em.persist(ReportedInstitutions.builder().institutionName("E2E Report "+project).knownAs("")
          .reportType(ReportTypeEnum.BogusInstitute).status(ReportedInstitutionsStatus.Submitted)
          .address(address).refNumber("E2E-"+project).investigator(investigator).reporterName("Synthetic")
          .reporterSurname("Reporter").reporterEmail("reporter-"+project+"@example.invalid")
          .reporterCell("0710000000").createDate(now).deleted(false).build());
    }
    PublicReportFixtures.seed(em, now, admin, supervisor, type, courseType, level, city, province, investigator);
    if (mobileDirectoryFixtures) {
      MobileDirectoryFixtures.seed(em, now, admin, supervisor, gauteng, mobileApplyBaseUrl);
      for (ReportedInstitutionsStatus status : Arrays.asList(
          ReportedInstitutionsStatus.UnderInvestigation, ReportedInstitutionsStatus.InvestigationPending)) {
        String suffix = status == ReportedInstitutionsStatus.UnderInvestigation ? "UNDER" : "PENDING";
        em.persist(ReportedInstitutions.builder().institutionName("E2E " + suffix + " Report mobile").knownAs("")
            .reportType(ReportTypeEnum.BogusInstitute).status(status)
            .refNumber("E2E-" + suffix + "-mobile").investigator(investigator).reporterName("Synthetic")
            .reporterSurname("Reporter").reporterEmail("mobile-status-" + suffix.toLowerCase(Locale.ROOT) + "@example.invalid")
            .reporterCell("0710000000").createDate(now).deleted(false).build());
      }
    }
    config("DISPLAY_DEFAULT_IMAGES", "true");
    config("DEFAULT_PROFILE_IMAGE", "/assets/images/profile.png");
    config("DEFAULT_INST_IMAGE", "/assets/images/profile.png");
    config("DEFAULT_TASK_IMAGE", "/assets/images/profile.png");
    config("IMAGES_URL", "/assets/images/");
    config("ENABLE_EMAIL_SCHEDULER", "true");
    config("CONTACT_US", "support@example.invalid");
    config("DATA_PRIVACY_URL", "/#/login?dispaly-form=data-privacy");
    config("MAIL_USER", "no-real-mail@example.invalid");
    config("MAIL_PASS", "synthetic-only");
  }

  private void config(String code, String value) {
    em.persist(AppConfig.builder().code(code).value(value).createDate(now).deleted(false).build());
  }

  private User user(String username, String surname, String idNumber, Title title, Gender gender,
      Map<ERole,Role> roles, ERole extra, PasswordEncoder encoder, boolean first) {
    User user = User.builder().username(username+"@example.invalid").email(username+"@example.invalid").name("E2E")
        .surname(surname).cellNumber("0710000000").rsaId(idNumber).dob(new Date(631152000000L))
        .title(title).gender(gender).password(encoder.encode("E2ePassword123@")).enabled(true)
        .status(UsersStatusEnum.Active).createDate(now).deleted(false).changePassword(first)
        .roles(new HashSet<>()).build();
    em.persist(user);
    em.persist(UserRole.builder().user(user).role(roles.get(ERole.ROLE_USER)).createDate(now).build());
    if (extra != null) em.persist(UserRole.builder().user(user).role(roles.get(extra)).createDate(now).build());
    return user;
  }
}

@RestController
@Profile("e2e")
class E2eReady {
  @Value("${TV_E2E_RUN_ID}") private String run;
  private volatile boolean ready;
  void markReady() { ready = true; }
  @GetMapping("/api/test/e2e-ready")
  public Map<String,Object> status() {
    Map<String,Object> result = new HashMap<>();
    result.put("ready", ready);
    result.put("runId", run);
    result.put("database", "tertiary_verify_e2e");
    return result;
  }
}

