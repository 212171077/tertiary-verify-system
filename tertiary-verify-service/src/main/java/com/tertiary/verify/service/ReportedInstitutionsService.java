package com.tertiary.verify.service;

import com.tertiary.verify.data_model.model.beans.*;
import com.tertiary.verify.data_model.model.entities.*;
import com.tertiary.verify.data_model.model.entities.Role;
import com.tertiary.verify.data_model.model.entities.User;
import com.tertiary.verify.data_model.model.entities.enums.ERole;
import com.tertiary.verify.data_model.model.entities.enums.ReportTypeEnum;
import com.tertiary.verify.data_model.model.entities.enums.ReportedInstitutionsStatus;
import com.tertiary.verify.data_model.model.entities.lookup.*;
import com.tertiary.verify.data_model.model.repositories.ReportedInstitutionsRepository;
import com.tertiary.verify.data_model.model.repositories.RoleRepository;
import com.tertiary.verify.data_model.model.repositories.UserRoleRepository;
import com.tertiary.verify.framework.AbstractService;
import com.tertiary.verify.mail.MailSender;
import com.tertiary.verify.service.lookup.CourseService;
import com.tertiary.verify.service.lookup.ProvinceService;
import com.tertiary.verify.utils.CommonUtil;
import java.util.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.cache.annotation.CacheEvict;
import org.springframework.cache.annotation.Cacheable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.util.HtmlUtils;

@Service
public class ReportedInstitutionsService extends AbstractService {
  @Autowired private ReportedInstitutionsRepository repository;
  @Autowired private ReportedInstitutionCourseService reportedInstitutionCourseService;
  @Autowired private AddressService addressService;
  @Autowired private RoleRepository roleRepository;
  @Autowired private UserRoleRepository userRoleRepository;
  @Autowired private InstitutionService institutionService;
  @Autowired private CourseService courseService;
  @Autowired private MailSender mailSender;
  @Autowired private ProvinceService provinceService;


  @CacheEvict(value = "reported_institutions", allEntries = true)
  public void saveReportedInstitutions(ReportedInstitutions reportedInstitutions) {
    if (reportedInstitutions.getId() == null) {
      reportedInstitutions.setDeleted(false);
      reportedInstitutions.setCreateDate(new Date());
    } else {
      reportedInstitutions.setLastUpdateDate(new Date());
    }
    repository.save(reportedInstitutions);
  }

  public List<ReportedInstitutionBean> getReportedInstitutionBean(
      Province province, Integer year, Integer mon) {
    if (province != null && year != null && mon != null) {
      return repository.getReportedInstitutionBean(province, year, mon);
    } else if (province != null && year != null) {
      return repository.getReportedInstitutionBean(province, year);
    } else if (province != null && mon != null) {
      return repository.getReportedInstitutionBeanByMonAndProvince(province, mon);
    } else if (year != null && mon != null) {
      return repository.getReportedInstitutionBean(year, mon);
    } else if (year != null) {
      return repository.getReportedInstitutionBean(year);
    } else if (mon != null) {
      return repository.getReportedInstitutionBean(mon);
    } else {
      return repository.getReportedInstitutionBean();
    }
  }

  @CacheEvict(value = "reported_institutions", allEntries = true)
  @Transactional(rollbackFor = Exception.class)
  public String reportBogusCourse(ReportCourseRequest request) throws Exception {
    ReportedInstitutions reportedInstitutions = new ReportedInstitutions();
    reportedInstitutions.setReportType(ReportTypeEnum.BogusCourses);
    if (request.getInstId() != null) {
      Institution institution = institutionService.findById(request.getInstId());
      if (institution == null) throw new IllegalArgumentException("Invalid institution ID");
      reportedInstitutions.setInstitution(institution);
      // Snapshot the name for historic reports if an institution is later removed.
      reportedInstitutions.setInstitutionName(institution.getInstitutionName());
    } else {
      if (request.getInstName() == null || request.getInstName().trim().isEmpty()) throw new IllegalArgumentException("Please enter an institution name");
      reportedInstitutions.setInstitutionName(request.getInstName().trim());
      reportedInstitutions.setKnownAs(
          request.getInstKnownAs() == null || request.getInstKnownAs().equalsIgnoreCase("null")
              ? null
              : request.getInstKnownAs());
    }
    reportedInstitutions.setReporterName(request.getUserName());
    reportedInstitutions.setReporterSurname(request.getUserSurname());
    reportedInstitutions.setReporterEmail(request.getUserEmail());
    reportedInstitutions.setReporterCell(request.getUserCellNumber());
    reportedInstitutions.setAdditionalInfo(request.getAdditionalInfo());

    ArrayList<ReportedInstitutionCourse> reportedInstitutionCourseList = new ArrayList<>();
    ReportedInstitutionCourse course = new ReportedInstitutionCourse();
    if (request.getCourseId() != null) {
      Course selected = courseService.findById(request.getCourseId());
      if (selected == null) throw new IllegalArgumentException("Invalid course ID");
      course.setCourse(selected);
    } else {
      if (request.getCourseDesc() == null || request.getCourseDesc().trim().isEmpty()) throw new IllegalArgumentException("Please enter a course description");
      course.setCourseType(request.getCourseType());
      course.setCourseLevel(request.getCourseLevel());
      course.setCourseDesc(request.getCourseDesc());
    }
    reportedInstitutionCourseList.add(course);

    return submitReportedInstitutions(reportedInstitutions, null, reportedInstitutionCourseList);
  }

  @CacheEvict(value = "reported_institutions", allEntries = true)
  @Transactional(rollbackFor = Exception.class)
  public String reportBogusInstitution(ReportInstitutionRequest request) throws Exception {
    ReportedInstitutions reportedInstitutions = new ReportedInstitutions();
    reportedInstitutions.setReportType(ReportTypeEnum.BogusInstitute);

    reportedInstitutions.setReporterName(request.getUserName());
    reportedInstitutions.setReporterSurname(request.getUserSurname());
    reportedInstitutions.setReporterEmail(request.getUserEmail());
    reportedInstitutions.setReporterCell(request.getUserCellNumber());

    reportedInstitutions.setInstitutionName(request.getInstName());
    reportedInstitutions.setKnownAs(
        request.getInstKnownAs() == null || request.getInstKnownAs().equalsIgnoreCase("null")
            ? ""
            : request.getInstKnownAs());

    reportedInstitutions.setAdditionalInfo(request.getAdditionalInfo());

    Address address = new Address();
    address.setAddressLine1(request.getInstAddressLine1());
    address.setAddressLine2(request.getInstAddressLine2());
    address.setAddressLine3(request.getInstAddressLine3());
    address.setSuburb(request.getInstSuburb());
    address.setCode(request.getInstPostalCode());
    Province province = provinceService.findByName(request.getProvinceName());
    if (province == null) throw new IllegalArgumentException("Invalid province");
    address.setProvince(province);

    return submitReportedInstitutions(reportedInstitutions, address, null);
  }

  @CacheEvict(value = "reported_institutions", allEntries = true)
  private String submitReportedInstitutions(
      ReportedInstitutions reportedInstitutions,
      Address address,
      ArrayList<ReportedInstitutionCourse> reportedInstitutionCourseList) {
    if (reportedInstitutions.getId() == null) {
      reportedInstitutions.setStatus(ReportedInstitutionsStatus.Submitted);
      reportedInstitutions.setCreateDate(new Date());
      User investigator = getInvestigator();
      reportedInstitutions.setInvestigator(investigator);
      reportedInstitutions.setDeleted(false);
      // References are bearer capabilities for a public tracking endpoint.
      // Use a cryptographically random UUID instead of a short, guessable time/ID code.
      reportedInstitutions.setRefNumber(UUID.randomUUID().toString().replace("-", "").toUpperCase(Locale.ROOT));
      if (investigator != null) {
        sendEmailNotificationToInvestigator(investigator, reportedInstitutions.getRefNumber());
      }
    }
    if (address != null) {
      addressService.saveAddress(address);
      reportedInstitutions.setAddress(address);
    }
    repository.save(reportedInstitutions);
    if (reportedInstitutionCourseList != null && !reportedInstitutionCourseList.isEmpty()) {
      for (ReportedInstitutionCourse c : reportedInstitutionCourseList) {
        c.setReportedInstitution(reportedInstitutions);
        reportedInstitutionCourseService.saveReportedInstitutionCourse(c);
      }
    }

    sendRefeNumberToReport(reportedInstitutions);
    return reportedInstitutions.getRefNumber();
  }

  @CacheEvict(value = "reported_institutions", allEntries = true)
  public void deleteReportedInstitutions(ReportedInstitutions reportedInstitutions) {
    repository.delete(reportedInstitutions);
  }

  @CacheEvict(value = "reported_institutions", allEntries = true)
  public void deleteReportedInstitutionsByID(Integer arg0) {
    repository.deleteById(arg0);
  }

  public List<ReportedInstitutions> findAllReportedInstitutions() {
    return repository.findByDeleted(false);
  }

  public Optional<ReportedInstitutions> findReportedInstitutionsById(Integer arg0) {
    return repository.findById(arg0);
  }

  public ReportedInstitutions findByRefNumber(String refNumber) {
    return repository.findByRefNumberIgnoreCaseAndDeleted(refNumber, false);
  }

  public List<ReportedInstitutions> findByInvestigatorAndStatusNot(
      User investigator, ReportedInstitutionsStatus status) {
    return repository.findByInvestigatorAndStatusNot(investigator, status);
  }

  public ReportedInstitutions findById(Long id) {
    return repository.findById(id);
  }

  public ReportedInstitutions findByIdForUpdate(Long id) {
    return repository.findByIdForUpdate(id);
  }

  public long countAll() {
    return repository.countByDeleted(false);
  }

  public long countByStatus(ReportedInstitutionsStatus status) {
    return repository.countByStatusAndDeleted(status, false);
  }

  public User getInvestigator() {
    Optional<Role> role = roleRepository.findByName(ERole.ROLE_INV);
    if (!role.isPresent()) return null;
    List<UserRole> candidates = userRoleRepository.findByRole(role.get());
    if (candidates == null) return null;
    return candidates.stream().map(UserRole::getUser)
        .filter(Objects::nonNull)
        .filter(user -> !Boolean.TRUE.equals(user.getDeleted()) && Boolean.TRUE.equals(user.getEnabled()))
        .min(Comparator.<User>comparingLong(repository::countByInvestigator).thenComparing(User::getId))
        .orElse(null);
  }

  private void sendEmailNotificationToInvestigator(User u, String reference) {

    try {
      String welcome =
          "<p>Dear #NAME#,</p>"
              + "<p>We are writing to inform you that a report of a bogus institution "
              + "has been submitted on our application. As a responsible member of our "
              + "team, We believe it is important to bring this to your attention so that "
              + "appropriate action can be taken.</p>"
              + "<p>We would like to request that you login to the "
              + "website and review the report for more details. The reference number is " + HtmlUtils.htmlEscape(reference) + ".</p>"
              + "<p>We encourage you to take immediate action to investigate "
              + "the legitimacy of this institution and take necessary steps "
              + "to ensure that our institution's standards are maintained.</p>"
              + "<p>Thank you for your attention to this matter. "
              + "We look forward to your prompt action on this issue.</p>";
      welcome = welcome.replace("#NAME#", HtmlUtils.htmlEscape(u.getName() + " " + u.getSurname()));
      Mail mail = new Mail();
      mail.setContent(welcome);
      mail.setFrom("info@tertiaryverify.co.za");
      String[] to = {u.getEmail()};
      mail.setTo(to);
      mail.setSubject("Reporting a Bogus Institution");
      mail.setCc(to);
      mailSender.saveEmail(mail);
    } catch (Exception e) {
      logger.error("Error", e);
    }
  }

  private void sendRefeNumberToReport(ReportedInstitutions reportedInstitution) {

    try {
      String welcome =
          "<p>Dear #NAME#,</p>"
              + "<p>We are writing to provide you with the reference number for "
              + "the report you recently submitted regarding the institution in "
              + "question. The reference number for your report is "
              + reportedInstitution.getRefNumber()
              + ".</p>"
              + "<p>We appreciate your efforts in reporting this institution and "
              + "bringing it to our attention. Your report will be reviewed and "
              + "investigated to determine its legitimacy, and appropriate action "
              + "will be taken as necessary.</p>"
              + "<p>You can use the reference number provided to check the status "
              + "of your report at any time. Simply use the mobile application and "
              + "click \"Check Report Status\" button,  enter the reference number in the "
              + "search field, and the status of your report will be displayed.</p>"
              + "<p>Please keep this reference number for your records. If you have "
              + "any further information or evidence to support your report, please do not "
              + "hesitate to contact us and provide the reference number for easy "
              + "identification of your report.</p>"
              + "<p>Thank you for your cooperation and support in ensuring the "
              + "standards and legitimacy of institutions in our system.</p>";
      welcome =
          welcome.replace(
              "#NAME#",
              HtmlUtils.htmlEscape(reportedInstitution.getReporterName() + " " + reportedInstitution.getReporterSurname()));
      Mail mail = new Mail();
      mail.setContent(welcome);
      mail.setFrom("info@tertiaryverify.co.za");
      String[] to = {reportedInstitution.getReporterEmail()};
      mail.setTo(to);
      mail.setSubject("Reference Number for Reported Institution");
      mail.setCc(to);
      mailSender.saveEmail(mail);
    } catch (Exception e) {
      logger.error("Error", e);
    }
  }

}

