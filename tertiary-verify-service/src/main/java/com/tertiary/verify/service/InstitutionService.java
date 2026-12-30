package com.tertiary.verify.service;

import com.tertiary.verify.data_model.model.beans.*;
import com.tertiary.verify.data_model.model.entities.*;
import com.tertiary.verify.data_model.model.entities.Role;
import com.tertiary.verify.data_model.model.entities.User;
import com.tertiary.verify.data_model.model.entities.enums.ApprovalStatusEnum;
import com.tertiary.verify.data_model.model.entities.enums.ERole;
import com.tertiary.verify.data_model.model.entities.enums.UsersStatusEnum;
import com.tertiary.verify.data_model.model.entities.lookup.*;
import com.tertiary.verify.data_model.model.repositories.*;
import com.tertiary.verify.framework.AbstractService;
import com.tertiary.verify.mail.MailSender;
import com.tertiary.verify.service.lookup.CourseService;
import com.tertiary.verify.service.lookup.InstitutionTypeService;
import com.tertiary.verify.service.lookup.RejectReasonService;
import com.tertiary.verify.utils.AppUtility;
import java.util.*;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.Instant;
import java.util.Date;
import java.util.stream.Collectors;
import javax.persistence.NonUniqueResultException;
import javax.validation.ValidationException;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.cache.annotation.CacheEvict;
import org.springframework.cache.annotation.Cacheable;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.http.MediaType;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.core.Authentication;
import com.tertiary.verify.security.services.impl.UserDetailsImpl;

@Service
public class InstitutionService extends AbstractService {
  private static final Logger LOGGER = LoggerFactory.getLogger(InstitutionService.class);
  @Autowired private InstitutionRepository repository;
  @Autowired private AddressService addressService;
  @Autowired private InstitutionCourseService institutionCourseService;
  @Autowired private RoleRepository roleRepository;
  @Autowired private UserRoleRepository userRoleRepository;
  @Autowired private MailSender mailSender;
  @Autowired private InstCourseAddressService instCourseAddressService;
  @Autowired private UserRepository userRepository;
  @Autowired private TaskRepository taskRepository;
  @Autowired private InstitutionTypeService institutionTypeService;
  @Autowired private CourseService courseService;
  @Autowired private InstitutionRejectReasonService institutionRejectReasonService;
  @Autowired private RejectReasonService rejectReasonService;

  @Autowired private TertiaryVerifyService tertiaryVerifyService;
  @Autowired private ImagesService imagesService;
  private static final String INSTITUTION_IMAGE_PREFIX = "institution-image:";

  @CacheEvict(value = "institutions", allEntries = true)
  public void saveInstitution(Institution institution) {
    if (institution.getId() == null) {
      institution.setDeleted(false);
      institution.setCreateDate(new Date());
    } else {
      institution.setLastUpdateDate(new Date());
    }
    repository.save(institution);
  }

  @Transactional
  @CacheEvict(value = {"institutions", "institution_course", "tasks"}, allEntries = true)
  public void createOrUpdateInstitution(
      RegisterInstitutionRequest request, ApprovalStatusEnum status) {
    LOGGER.info("Institution registration/update requested");
    User actor = userRepository.findByIdAndDeleted(request.getCreatorUserID(), false);
    if (actor == null) throw new ValidationException("Invalid submitting user");
    boolean createTask = status == ApprovalStatusEnum.RegistrationInProgress;
    Institution institution;
    if (createTask) {
      if (request.getId() != null) throw new ValidationException("Registration must not target an existing institution");
      institution = new Institution();
    } else {
      if (request.getId() == null) throw new ValidationException("An institution ID is required");
      institution = lockInstitution(request.getId());
      if (institution == null) throw new ValidationException("Invalid institution ID");
    }
    if (!isEndDateValid(request.getAccreditationStartDate(), request.getAccreditationEndDate())) {
      throw new ValidationException("Both accreditation dates must be supplied together, end date must be after start date and not before today");
    }
    InstitutionType type = institutionTypeService.findByDescription(request.getInstitutionType());
    if (type == null) throw new ValidationException("Invalid institution type");
    if (createTask) {
      institution.setCreatorUser(actor);
      institution.setQrCode("TV" + request.getAccreditationNumber() + getUniqueCode());
      institution.setStatus(ApprovalStatusEnum.RegistrationInProgress);
    } else {
      markForReapproval(institution);
      institution.setCreatorUser(actor);
    }

    institution.setInstitutionName(request.getInstitutionName().trim());
    institution.setKnownAs(
        request.getKnownAs() == null || request.getKnownAs().equalsIgnoreCase("null")
            ? ""
            : request.getKnownAs());
    institution.setContactNumber(request.getContactNumber());
    institution.setAlternativeContactNumber(request.getAlternativeContactNumber());
    institution.setEmail(request.getEmail());
    institution.setAccreditationStartDate(request.getAccreditationStartDate());
    institution.setAccreditationEndDate(request.getAccreditationEndDate());
    institution.setAccreditationNumber(request.getAccreditationNumber());
    institution.setImage(
        request.getImage() == null || request.getImage().trim().isEmpty()
            ? institution.getImage()
            : request.getImage());
    institution.setApplyLink(
        (request.getApplyLink() == null || request.getApplyLink().equalsIgnoreCase("null"))
            ? ""
            : request.getApplyLink());
    institution.setInstitutionType(type);

    saveInstitution(institution);
    if (createTask) {
      createInstitutionRegTask(actor, Institution.class.getName(), institution.getId(), institution.getUuid());
    }
  }

  private static final ZoneId ACCREDITATION_ZONE = ZoneId.of("Africa/Johannesburg");

  private static LocalDate dateOf(Date date) {
    return Instant.ofEpochMilli(date.getTime()).atZone(ACCREDITATION_ZONE).toLocalDate();
  }

  public boolean isEndDateValid(Date startDate, Date endDate) {
    if (startDate == null || endDate == null) return startDate == null && endDate == null;
    return dateOf(endDate).isAfter(dateOf(startDate))
        && !dateOf(endDate).isBefore(LocalDate.now(ACCREDITATION_ZONE));
  }

  public static boolean isCurrentlyAccredited(Institution institution) {
    if (institution == null || Boolean.TRUE.equals(institution.getDeleted())
        || institution.getAccreditationStartDate() == null || institution.getAccreditationEndDate() == null
        || !Arrays.asList(ApprovalStatusEnum.Approved, ApprovalStatusEnum.ProvisionalApproved)
            .contains(institution.getStatus())) return false;
    LocalDate today = LocalDate.now(ACCREDITATION_ZONE);
    return !dateOf(institution.getAccreditationStartDate()).isAfter(today)
        && !dateOf(institution.getAccreditationEndDate()).isBefore(today);
  }

  // Used by all material institution/campus/course edits before persisting.
  public static void markForReapproval(Institution institution) {
    if (institution.getStatus() != ApprovalStatusEnum.RegistrationInProgress) {
      institution.setStatus(ApprovalStatusEnum.UpdateInProgress);
    }
    institution.setApprovedBy(null);
    institution.setStatusUpdatedByScheduler(false);
  }

  // Record the real last editor for campus/course changes as well as withdrawing accreditation.
  public void markEditedByCurrentActor(Institution institution) {
    Authentication authentication = SecurityContextHolder.getContext().getAuthentication();
    if (authentication == null || !(authentication.getPrincipal() instanceof UserDetailsImpl)) {
      throw new ValidationException("Authenticated institution editor required");
    }
    User editor = userRepository.findByIdAndDeleted(((UserDetailsImpl) authentication.getPrincipal()).getId(), false);
    if (editor == null) throw new ValidationException("Invalid institution editor");
    markForReapproval(institution);
    institution.setCreatorUser(editor);
  }

  // Must be invoked within a transaction by every modifying workflow.
  public Institution lockInstitution(Long id) {
    return id == null ? null : repository.lockById(id);
  }

  private void createInstitutionRegTask(User user, String className, Long classId, String uuid) {
    Task task = new Task();
    task.setDescription("Complete Institution Registration");
    task.setUrl("#/pages/manage-institution?uuid=".concat(uuid));
    task.setUser(user);
    task.setCompleted(false);
    task.setImage("institution-reg.png");
    task.setCreateDate(new Date());
    task.setLastUpdateDate(new Date());
    task.setDeleted(false);
    task.setClassId(classId);
    task.setClassName(className);
    task.setObjective("This task pertains to finalizing your institution registration");
    task.setDeadline(AppUtility.addDaysToDate(new Date(), 15));
    task.setCreatedByUser(user);
    taskRepository.save(task);
    sendTaskCreationEmail(user);
  }

  @Transactional
  @CacheEvict(value = {"institutions", "institution_course", "tasks"}, allEntries = true)
  public void deleteInstitution(Institution institution) {
    institution = lockInstitution(institution.getId());
    if (institution == null) throw new ValidationException("Invalid institution ID");
    institution.setDeleted(true);
    repository.save(institution);
  }

  @Cacheable("institutions")
  public List<Institution> findAllInstitution() {
    return repository.findByDeleted(false);
  }

  @Transactional
  @CacheEvict(value = {"institutions", "institution_course"}, allEntries = true)
  public ResponseEntity<?> saveInstitutionCourse(InstitutionCourseRequest request) {

    Institution institution = lockInstitution(request.getInstitutionId());
    if (institution == null) {
      LOGGER.error("Invalid institution ID :{} ", request.getInstitutionId());
      return ResponseEntity.badRequest()
          .body(new MessageResponse(false, "Invalid institution ID", null));
    }

    Course course = courseService.findById(request.getCourseId());
    if (course == null || Boolean.TRUE.equals(course.getDeleted())) {
      LOGGER.error("Invalid course ID :{} ", request.getCourseId());
      return ResponseEntity.badRequest()
          .body(new MessageResponse(false, "Invalid course ID", null));
    }

    List<Long> addressIds = request.getAddressIdList();
    if (addressIds == null || addressIds.isEmpty() || addressIds.contains(null)
        || new HashSet<>(addressIds).size() != addressIds.size()) {
      return bad("Select at least one unique campus");
    }
    List<Address> addressList = addressService.findByIds(addressIds);
    if (addressList.size() != addressIds.size() || addressList.stream().anyMatch(
        address -> address.getInstitution() == null || !institution.getId().equals(address.getInstitution().getId()))) {
      LOGGER.error(
          "Invalid address ID(s) Address List Size:{},  Request address List Size:{}",
          addressList.size(),
          request.getAddressIdList().size());
      return ResponseEntity.badRequest()
          .body(new MessageResponse(false, "Invalid address ID(s)", null));
    }

    try {
      com.tertiary.verify.data_model.model.entities.InstitutionCourse instCourse =
          tertiaryVerifyService.findByInstitutionAndCourse(institution, course);

      if (instCourse != null) {
        return ResponseEntity.badRequest()
            .body(new MessageResponse(false, "Course already exist", null));
      }
    } catch (NonUniqueResultException e) {
      return ResponseEntity.badRequest()
          .body(
              new MessageResponse(
                  false,
                  "You have duplicate records for the selected course, please rectify",
                  null));
    }

    com.tertiary.verify.data_model.model.entities.InstitutionCourse institutionCourse =
        new com.tertiary.verify.data_model.model.entities.InstitutionCourse();
    institutionCourse.setInstitution(institution);
    institutionCourse.setCourse(course);
    institutionCourse.setCreateDate(new Date());

    ArrayList<InstCourseAddress> instCourseAddressList = new ArrayList<>();
    for (Address address : addressList) {
      InstCourseAddress instCourseAddress = new InstCourseAddress();
      instCourseAddress.setAddress(address);
      instCourseAddress.setInstitutionCourse(institutionCourse);
      instCourseAddress.setCreateDate(new Date());
      instCourseAddressList.add(instCourseAddress);
    }

    markEditedByCurrentActor(institution);
    saveInstitution(institution);

    institutionCourseService.saveInstitutionCourse(institutionCourse);
    instCourseAddressService.saveAll(instCourseAddressList);

    return ResponseEntity.ok()
        .body(new MessageResponse(true, "Institution course successfully saved", null));
  }

  @Transactional
  @CacheEvict(value = {"institutions", "institution_course", "tasks"}, allEntries = true)
  public ResponseEntity<?> confirmInstitutionDetails(ConfirmInstDetailsRequest request) {
    Institution institution = lockInstitution(request.getInstitutionId());
    if (institution == null) return bad("Invalid institution ID");
    ApprovalStatusEnum previous = institution.getStatus();
    if (previous != ApprovalStatusEnum.RegistrationInProgress && previous != ApprovalStatusEnum.UpdateInProgress) {
      return conflict("Only an institution being registered or updated may be submitted for review");
    }
    if (!hasAllRequiredInformation(institution)) {
      return bad("Incomplete submission: An institution must have at least one address and one offered course.");
    }
    if (!isEndDateValid(institution.getAccreditationStartDate(), institution.getAccreditationEndDate())) {
      return bad("Invalid accreditation dates");
    }
    User actor = userRepository.findByIdAndDeleted(request.getUserId(), false);
    if (actor == null) return bad("Invalid submitting user");
    Long editorId = institution.getCreatorUser() == null ? null : institution.getCreatorUser().getId();
    User supervisor = chooseSupervisor(institution, actor.getId(), editorId);
    if (supervisor == null) return conflict("No independent active supervisor is available");
    institution.setStatus(ApprovalStatusEnum.PendingApproval);
    institution.setCreatorUser(actor);
    institution.setSupervisor(supervisor);
    institution.setApprovedBy(null);
    institution.setStatusUpdatedByScheduler(false);
    saveInstitution(institution);
    closeRegistrationTasks(institution);
    sendEmailNotificationToSupervisor(supervisor, "<p>Institution " + institution.getInstitutionName().trim()
        + (previous == ApprovalStatusEnum.RegistrationInProgress ? " has been registered" : " has been updated")
        + " and requires your independent review. Please sign in to approve or reject.</p>");
    return ok("Institution details submitted");
  }

  @Transactional
  @CacheEvict(value = {"institutions", "institution_course"}, allEntries = true)
  public ResponseEntity<MessageResponse> updateImage(UpdatedImageRequest request) {
    Institution institution = lockInstitution(request.getId());
    if (institution != null) {
      markEditedByCurrentActor(institution);
      institution.setImage(request.getImageName());
      repository.save(institution);
      return ResponseEntity.ok(
              MessageResponse.builder().success(true).message("Image updated successfully").build());
    } else {
      return ResponseEntity.badRequest().body(new MessageResponse(false, "Institution not found", null));
    }
  }

  private void closeRegistrationTasks(Institution institution) {
    List<Task> tasks = taskRepository.findByClassIdAndClassName(institution.getId(), Institution.class.getName());
    for (Task task : tasks) {
      if (!task.isCompleted() && !Boolean.TRUE.equals(task.getDeleted())
          && "Complete Institution Registration".equals(task.getDescription())) {
        task.setCompleted(true);
        task.setLastUpdateDate(new Date());
        taskRepository.save(task);
      }
    }
  }

  @Transactional
  @CacheEvict(value = {"institutions", "institution_course"}, allEntries = true)
  public ResponseEntity<MessageResponse> updateInstitutionImage(InstitutionImageRequest request) {
    Institution institution = lockInstitution(request.getInstitutionId());
    if (institution == null) {
      return ResponseEntity.badRequest().body(new MessageResponse(false, "Institution not found", null));
    }
    byte[] normalized;
    try {
      normalized = ImageUploadSupport.decodeAndNormalize(request.getImage(), request.getContentType());
    } catch (ValidationException e) {
      return ResponseEntity.badRequest().body(new MessageResponse(false, e.getMessage(), null));
    }
    ImageModel image = findStoredInstitutionImage(institution);
    if (image == null) {
      image = new ImageModel();
      image.setName("institution-" + institution.getId());
    }
    image.setType("image/jpeg");
    image.setPic(normalized);
    image = imagesService.save(image);
    markEditedByCurrentActor(institution);
    institution.setImage(INSTITUTION_IMAGE_PREFIX + image.getId());
    repository.save(institution);
    return ResponseEntity.ok(new MessageResponse(true, "Institution image updated successfully",
        ImageUploadSupport.jpegDataUrl(normalized)));
  }

  public ImageModel findStoredInstitutionImage(Institution institution) {
    if (institution == null || institution.getImage() == null
        || !institution.getImage().startsWith(INSTITUTION_IMAGE_PREFIX)) return null;
    try {
      ImageModel image = imagesService.getById(Long.parseLong(
          institution.getImage().substring(INSTITUTION_IMAGE_PREFIX.length())));
      if (image != null && ("institution-" + institution.getId()).equals(image.getName())
          && "image/jpeg".equals(image.getType()) && image.getPic() != null) {
        return image;
      }
    } catch (NumberFormatException ignored) { }
    return null;
  }

  public ResponseEntity<byte[]> getPublicInstitutionImage(Long id) {
    Institution institution = repository.findByIdAndDeleted(id, false);
    // Keep newly uploaded content behind the approval boundary until the institution is published.
    if (institution == null || !isCurrentlyAccredited(institution)) {
      return ResponseEntity.notFound().build();
    }
    ImageModel image = findStoredInstitutionImage(institution);
    if (image == null) return ResponseEntity.notFound().build();
    return ResponseEntity.ok().contentType(MediaType.IMAGE_JPEG)
        .header("Cache-Control", "no-store")
        .body(image.getPic());
  }

  public boolean hasAllRequiredInformation(Institution institution) {
    List<InstCourseAddress> list = instCourseAddressService.findByInstitutionId(institution.getId());
    return list != null && list.stream().anyMatch(link -> link.getInstitutionCourse() != null
        && link.getInstitutionCourse().getCourse() != null
        && !Boolean.TRUE.equals(link.getInstitutionCourse().getCourse().getDeleted())
        && link.getAddress() != null && link.getAddress().getInstitution() != null
        && institution.getId().equals(link.getAddress().getInstitution().getId()));
  }

  public List<Institution> searchInstitution(String searchTerm, Province province) {
    List<Institution> institutionList = findAllInstitution();
    List<Institution> returnList = new ArrayList<>();
    if (institutionList != null && !institutionList.isEmpty()) {
      List<Institution> list =
          institutionList.stream()
              .filter(
                  institution ->
                      institution.getInstitutionName().trim().contains(searchTerm)
                          || institution.getKnownAs().contains(searchTerm))
              .collect(Collectors.toList());
      for (Institution i : list) {
        for (Address address : i.getAddressList()) {
          if (address.getProvince() == province) {
            returnList.add(i);
            break;
          }
        }
      }
    }
    returnList.sort(Comparator.comparing(Institution::getInstitutionName));
    return returnList;
  }

  public List<Institution> findByAccreditationNumber(String searchTerm) {
    List<Institution> list = findAllInstitution();
    if (!list.isEmpty()) {
      return list.stream()
          .filter(institution -> institution.getAccreditationNumber().equalsIgnoreCase(searchTerm))
          .collect(Collectors.toList());
    } else {
      return new ArrayList<>();
    }
  }

  private boolean isIndependentActiveSupervisor(User user, Long... independentOf) {
    return user != null && !Boolean.TRUE.equals(user.getDeleted())
        && Boolean.TRUE.equals(user.getEnabled())
        && user.getStatus() == UsersStatusEnum.Active
        && !Arrays.asList(independentOf).contains(user.getId())
        && user.getRoles().stream().anyMatch(role -> role.getName() == ERole.ROLE_SPVS);
  }

  private User chooseSupervisor(Institution institution, Long... independentOf) {
    if (isIndependentActiveSupervisor(institution.getSupervisor(), independentOf)) {
      return institution.getSupervisor();
    }
    return findAvailableSupervisor(independentOf);
  }

  private User findAvailableSupervisor(Long... independentOf) {
    Optional<Role> role = roleRepository.findByName(ERole.ROLE_SPVS);
    if (!role.isPresent()) return null;
    return userRoleRepository.findByRole(role.get()).stream()
        .map(UserRole::getUser)
        .filter(user -> isIndependentActiveSupervisor(user, independentOf))
        .min(Comparator.comparingLong((User user) -> repository.countBySupervisorAndDeleted(user, false))
            .thenComparing(User::getId)).orElse(null);
  }

  public User getSupervisor() throws Exception {
    User user = findAvailableSupervisor();
    if (user == null) throw new Exception("No supervisor to approve this institution details found");
    return user;
  }

  private void sendTaskCreationEmail(User u) {
    String mssg =
        "<p>We hope this message finds you well. "
            + "An important task has been assigned to "
            + "you regarding the completion of your institution "
            + "registration. To access the task and complete"
            + " your registration, please follow these steps:</p>"
            + "<p><b>Steps to Complete Registration:</b></p>"
            + "<ul>"
            + "<li><strong>Log in: </strong> Visit our Tertiary Verify "
            + "website and log in to your account using your credentials.</li>"
            + "<li><strong>Notification Icon: </strong> Once logged in, "
            + "locate the notification icon (usually represented by a bell icon) "
            + "on the top navigation bar of the website.</li>"
            + "<li><strong>Click on Task:</strong> Click on the "
            + "notification icon to open the dropdown menu. You "
            + "should see a task titled Complete Institution Registration. "
            + "Click on this task to access the details.</li>"
            + "<li><strong>Complete Registration: </strong> Within the task details, you will "
            + "find instructions on how to finalize your registration. Follow the provided "
            + "steps to ensure your registration is complete.</li>"
            + "</ul>"
            + "<p>If you encounter any issues or have questions "
            + "during the registration process, please don't "
            + "hesitate to reach out to our support team</p>";

    try {
      String welcome = "<p>Dear #NAME#,</p>" + mssg;
      welcome = welcome.replaceAll("#NAME#", u.getName() + " " + u.getSurname());
      Mail mail = new Mail();
      mail.setContent(welcome);
      mail.setFrom("info@tertiaryverify.co.za");
      String[] to = {u.getEmail()};
      mail.setTo(to);
      mail.setSubject("Complete Institution Registration");
      mail.setCc(to);
      mailSender.saveEmail(mail);
    } catch (Exception e) {
      logger.error("Error: ", e);
    }
  }

  private void sendPrioritisationEmailEmail(User u) {
    String mssg =
        "<p>We hope this message finds you well. "
            + "An important task has been assigned to "
            + "you regarding the completion institution prioritisation. "
            + "To access the task and action it, please follow these steps:</p>"
            + "<p><b>Steps to prioritise/de-prioritise:</b></p>"
            + "<ul>"
            + "<li><strong>Log in: </strong> Visit our Tertiary Verify "
            + "website and log in to your account using your credentials.</li>"
            + "<li><strong>Notification Icon: </strong> Once logged in, "
            + "locate the notification icon (usually represented by a bell icon) "
            + "on the top navigation bar of the website.</li>"
            + "<li><strong>Click on Task:</strong> Click on the "
            + "notification icon to open the dropdown menu. You "
            + "should see a task titled Institution prioritisation. "
            + "Click on this task to access the details.</li>"
            + "<li><strong>Action the task: </strong> Approve or reject the change</li>"
            + "</ul>"
            + "<p>If you encounter any issues or have questions "
            + "during the registration process, please don't "
            + "hesitate to reach out to our support team</p>";

    try {
      String welcome = "<p>Dear #NAME#,</p>" + mssg;
      welcome = welcome.replaceAll("#NAME#", u.getName() + " " + u.getSurname());
      Mail mail = new Mail();
      mail.setContent(welcome);
      mail.setFrom("info@tertiaryverify.co.za");
      String[] to = {u.getEmail()};
      mail.setTo(to);
      mail.setSubject("Institution prioritisation");
      mail.setCc(to);
      mailSender.saveEmail(mail);
    } catch (Exception e) {
      logger.error("Error: ", e);
    }
  }

  private void sendEmailNotificationToSupervisor(User u, String mssg) {

    try {
      String welcome = "<p>Dear #NAME#,</p>" + mssg;
      welcome = welcome.replaceAll("#NAME#", u.getName() + " " + u.getSurname());
      Mail mail = new Mail();
      mail.setContent(welcome);
      mail.setFrom("info@tertiaryverify.co.za");
      String[] to = {u.getEmail()};
      mail.setTo(to);
      mail.setSubject("Institution Registration");
      mail.setCc(to);
      mailSender.saveEmail(mail);
    } catch (Exception e) {
      logger.error("Error", e);
    }
  }

  public void sendApprovedInstitutionEmail(User u, String instName) {

    try {
      String welcome =
          "<p>Dear #NAME#,</p>"
              + "<p>We are pleased to inform you that "
              + instName
              + " registration has been approved by our team.</p>"
              + "<p>Your application has successfully met all the necessary requirements and standards, "
              + "and we are delighted to welcome you to our community.</p>";

      welcome = welcome.replaceAll("#NAME#", u.getName() + " " + u.getSurname());
      Mail mail = new Mail();
      mail.setContent(welcome);
      mail.setFrom("info@tertiaryverify.co.za");
      String[] to = {u.getEmail()};
      mail.setTo(to);
      mail.setSubject("Institution Approved");
      mail.setCc(to);
      mailSender.saveEmail(mail);
    } catch (Exception e) {
      logger.error("Error ", e);
    }
  }

  public void sendRejectedInstitutionEmail(
      User u, String instName, List<RejectReason> rejectReasons) {
    try {
      StringBuilder rejectReason = new StringBuilder("<ul>");
      for (RejectReason reason : rejectReasons) {
        rejectReason
            .append("<li>" + "<strong>")
            .append(reason.getDescription())
            .append("</strong>")
            .append("<br/>")
            .append("<p style=\"color: gray; margin-top: 0\">")
            .append(reason.getDetailInfo())
            .append("</p>")
            .append("</li>");
      }
      rejectReason.append("</ul>");

      String welcome =
          "<p>Dear #NAME#,</p>"
              + "<p>We regret to inform you that "
              + instName
              + " registration  on tertiary verify "
              + " has been rejected.</p>"
              + "<p>Our team carefully evaluated your application and determined that it does not "
              + "meet our requirements for registration. The reasons for the rejection are as follows:</p>"
              + rejectReason
              + "<p>I understand that this news may be disappointing, and I want to assure you that we "
              + "thoroughly reviewed your application and came to this decision after careful consideration.</p>"
              + "<p>If you have any questions or concerns about this decision, please feel free to contact us. "
              + "We will be happy to provide you with additional information regarding the reasons for the rejection "
              + "and any steps you can take to improve your chances of successful registration in the future.</p>";

      welcome = welcome.replaceAll("#NAME#", u.getName() + " " + u.getSurname());
      Mail mail = new Mail();
      mail.setContent(welcome);
      mail.setFrom("info@tertiaryverify.co.za");
      String[] to = {u.getEmail()};
      mail.setTo(to);
      mail.setSubject("Institution Rejected");
      mail.setCc(to);
      mailSender.saveEmail(mail);
    } catch (Exception e) {
      logger.error("Error", e);
    }
  }

  /**
   * should the date of the Accreditation end date pass without a renewal... the Institution must
   * lose its accreditation. Meaning if accreditation end date is 17 January 2019, by midnight of
   * that end date...it not be accredited. It must not be found on 18 January 2019
   */
  @Transactional
  @CacheEvict(value = {"institutions", "institution_course"}, allEntries = true)
  public void updateExpiredInstitution() {
    // Accreditation is valid through the declared end date in South Africa.
    Date startOfToday = Date.from(LocalDate.now(ACCREDITATION_ZONE)
        .atStartOfDay(ACCREDITATION_ZONE).toInstant());
    List<Institution> list = repository.findByDeletedAndAccreditationEndDateLessThan(false, startOfToday);
    for (Institution candidate : list) {
      Institution institution = lockInstitution(candidate.getId());
      if (institution != null && institution.getAccreditationEndDate() != null
          && institution.getAccreditationEndDate().before(startOfToday)
          && Arrays.asList(ApprovalStatusEnum.Approved, ApprovalStatusEnum.ProvisionalApproved)
              .contains(institution.getStatus())) {
        institution.setStatusUpdatedByScheduler(true);
        institution.setStatus(ApprovalStatusEnum.EndDateExpired);
        saveInstitution(institution);
      }
    }
  }

  public Institution findInstitutionByQRCode(String searchTerm) {
    return repository.findInstitutionByQRCodeAndDeleted(searchTerm, false);
  }

  public Institution findInstitutionById(Long id) {
    return repository.findInstitutionByIdAndDeleted(id, false);
  }

  public List<Institution> findInstitutionByName(String name) {
    return repository.findInstitutionByNameAndDeleted(name, false);
  }

  public List<Institution> searchByInstitutionName(
      String institutionName, ApprovalStatusEnum status) {
    return repository.searchByInstitutionNameAndDeleted(institutionName, status, false);
  }

  public long countByInstitutionName(String institutionName, ApprovalStatusEnum status) {
    return repository.countByInstitutionNameAndDeleted(institutionName, status, false);
  }

  public long countAll() {
    return repository.count();
  }

  public Institution findById(Long id) {
    return repository.findByIdAndDeleted(id, false);
  }

  public long countByInstitutionType(InstitutionType institutionType) {
    return repository.countByInstitutionTypeAndDeleted(institutionType, false);
  }

  public String getUniqueCode() {
    int leftLimit = 97; // letter 'a'
    int rightLimit = 122; // letter 'z'
    int targetStringLength = 10;
    Random random = new Random();
    StringBuilder buffer = new StringBuilder(targetStringLength);
    for (int i = 0; i < targetStringLength; i++) {
      int randomLimitedInt = leftLimit + (int) (random.nextFloat() * (rightLimit - leftLimit + 1));
      buffer.append((char) randomLimitedInt);
    }
    long millis = System.currentTimeMillis();
    return buffer.toString().toUpperCase() + millis;
  }

  private static ResponseEntity<MessageResponse> bad(String message) {
    return ResponseEntity.badRequest().body(new MessageResponse(false, message, null));
  }

  private static ResponseEntity<MessageResponse> forbidden(String message) {
    return ResponseEntity.status(HttpStatus.FORBIDDEN).body(new MessageResponse(false, message, null));
  }

  private static ResponseEntity<MessageResponse> conflict(String message) {
    return ResponseEntity.status(HttpStatus.CONFLICT).body(new MessageResponse(false, message, null));
  }

  private static ResponseEntity<MessageResponse> ok(String message) {
    return ResponseEntity.ok(new MessageResponse(true, message, null));
  }

  @Transactional
  @CacheEvict(value = {"institutions", "institution_course"}, allEntries = true)
  public ResponseEntity<?> updateAccreditationStartDate(UpdateAccreStartDateRequest request, Long actorId) {
    Institution institution = lockInstitution(request.getInstitutionId());
    if (institution == null || request.getStartDate() == null) return bad("Invalid institution or start date");
    Date endDate = Date.from(dateOf(request.getStartDate()).plusYears(5)
        .atStartOfDay(ACCREDITATION_ZONE).toInstant());
    if (!isEndDateValid(request.getStartDate(), endDate)) return bad("The proposed accreditation end date has passed");
    if (institution.getStatus() == ApprovalStatusEnum.RegistrationInProgress
        || institution.getStatus() == ApprovalStatusEnum.UpdateInProgress) {
      return conflict("Complete the registration/update wizard before renewing accreditation");
    }
    if (!hasAllRequiredInformation(institution)) return bad("Complete required campus and course information before renewal");
    User actor = userRepository.findByIdAndDeleted(actorId, false);
    if (actor == null) return bad("Invalid submitting user");
    User supervisor = chooseSupervisor(institution, actorId);
    if (supervisor == null) return conflict("No independent active supervisor is available");
    institution.setAccreditationStartDate(request.getStartDate());
    institution.setAccreditationEndDate(endDate);
    institution.setStatus(ApprovalStatusEnum.PendingApproval);
    institution.setApprovedBy(null);
    institution.setCreatorUser(actor);
    institution.setSupervisor(supervisor);
    institution.setStatusUpdatedByScheduler(false);
    saveInstitution(institution);
    sendEmailNotificationToSupervisor(supervisor, "<p>Institution " + institution.getInstitutionName().trim()
        + " has renewed its accreditation dates and requires independent approval.</p>");
    return ok("Accreditation Start Date updated");
  }

  @Transactional
  @CacheEvict(value = {"institutions", "institution_course"}, allEntries = true)
  public ResponseEntity<?> updateInstitutionStatus(UpdateStatusRequest request, Long actorId) {
    Institution institution = lockInstitution(request.getInstitutionId());
    if (institution == null) return bad("Invalid institution ID");
    // The only supported direct status action in the web app is manual expiry.
    // Approve/reject always go through the dedicated independent review endpoints.
    if (request.getStatus() != ApprovalStatusEnum.Expired) return bad("Use the institution review workflow to change approval status");
    if (!Arrays.asList(ApprovalStatusEnum.Approved, ApprovalStatusEnum.ProvisionalApproved).contains(institution.getStatus())) {
      return conflict("Only an accredited institution can be manually expired");
    }
    if (userRepository.findByIdAndDeleted(actorId, false) == null) return bad("Invalid submitting user");
    institution.setStatus(ApprovalStatusEnum.Expired);
    institution.setStatusUpdatedByScheduler(false);
    saveInstitution(institution);
    User supervisor = institution.getSupervisor();
    if (supervisor != null && !Boolean.TRUE.equals(supervisor.getDeleted())) {
      sendEmailNotificationToSupervisor(supervisor, "<p>Institution " + institution.getInstitutionName().trim()
          + " has been manually expired.</p>");
    }
    return ok("Institution status updated");
  }

  private ResponseEntity<?> validateReview(Institution institution, Long actorId) {
    if (institution == null) return bad("Invalid institution ID");
    if (institution.getStatus() != ApprovalStatusEnum.PendingApproval) return conflict("Institution is not pending approval");
    if (institution.getSupervisor() == null || !Objects.equals(institution.getSupervisor().getId(), actorId)
        || !isIndependentActiveSupervisor(institution.getSupervisor(),
            institution.getCreatorUser() == null ? null : institution.getCreatorUser().getId())) {
      return forbidden("Only the assigned independent supervisor may review this institution");
    }
    return null;
  }

  @Transactional
  @CacheEvict(value = {"institutions", "institution_course"}, allEntries = true)
  public ResponseEntity<?> approveInstitution(ApproveInstitutionRequest request) {
    Institution institution = lockInstitution(request.getInstitutionId());
    ResponseEntity<?> error = validateReview(institution, request.getUserId());
    if (error != null) return error;
    if (!hasAllRequiredInformation(institution)) return bad("Institution is incomplete");
    if (!isEndDateValid(institution.getAccreditationStartDate(), institution.getAccreditationEndDate())) {
      return bad("Invalid accreditation dates");
    }
    if (institution.getAccreditationStartDate() == null) {
      Date start = new Date();
      institution.setAccreditationStartDate(start);
      institution.setAccreditationEndDate(Date.from(dateOf(start).plusYears(5)
          .atStartOfDay(ACCREDITATION_ZONE).toInstant()));
    }
    institution.setApprovedBy(institution.getSupervisor());
    institution.setStatus(ApprovalStatusEnum.Approved);
    institution.setStatusUpdatedByScheduler(false);
    saveInstitution(institution);
    sendApprovedInstitutionEmail(institution.getCreatorUser(), institution.getInstitutionName().trim());
    return ok("Institution approved");
  }

  @Transactional
  @CacheEvict(value = {"institutions", "institution_course", "institution_reject_reasons"}, allEntries = true)
  public ResponseEntity<?> rejectInstitution(RejectInstitutionRequest request) {
    Institution institution = lockInstitution(request.getInstitutionId());
    ResponseEntity<?> error = validateReview(institution, request.getUserId());
    if (error != null) return error;
    List<Long> reasonIds = request.getRejectReasonIdList();
    if (reasonIds == null || reasonIds.isEmpty() || reasonIds.contains(null)
        || new HashSet<>(reasonIds).size() != reasonIds.size()) {
      return bad("Select at least one unique rejection reason");
    }
    List<RejectReason> reasons = new ArrayList<>();
    // Validate all reasons before making any persistent change.
    for (Long id : reasonIds) {
      RejectReason reason = rejectReasonService.findById(id);
      if (reason == null || Boolean.TRUE.equals(reason.getDeleted())) return bad("Invalid rejection reason ID");
      reasons.add(reason);
    }
    for (RejectReason reason : reasons) {
      InstitutionRejectReason record = new InstitutionRejectReason();
      record.setInstitution(institution);
      record.setRejectReason(reason);
      institutionRejectReasonService.saveInstitutionRejectReason(record);
    }
    institution.setStatus(ApprovalStatusEnum.Rejected);
    institution.setApprovedBy(null);
    saveInstitution(institution);
    sendRejectedInstitutionEmail(institution.getCreatorUser(), institution.getInstitutionName().trim(), reasons);
    return ok("Institution rejected");
  }

  @Transactional
  @CacheEvict(value = {"institutions", "institution_course", "tasks"}, allEntries = true)
  public ResponseEntity<?> prioritizeInstitution(PrioritizeInstitutionRequest request) {
    return requestPriority(request.getUuid(), true, request.getUserId());
  }

  @Transactional
  @CacheEvict(value = {"institutions", "institution_course", "tasks"}, allEntries = true)
  public ResponseEntity<?> deprioritizeInstitution(DeprioritizeInstitutionRequest request) {
    return requestPriority(request.getUuid(), false, request.getUserId());
  }

  private ResponseEntity<?> requestPriority(String uuid, boolean prioritise, Long userId) {
    Institution institution = uuid == null ? null : repository.lockByUuid(uuid);
    if (institution == null) return bad("Invalid institution UUID");
    if (!Arrays.asList(ApprovalStatusEnum.Approved, ApprovalStatusEnum.ProvisionalApproved).contains(institution.getStatus()))
      return conflict("Only accredited institutions may request prioritisation changes");
    if (institution.isPrioritize() == prioritise) return conflict("Institution is already in the requested priority state");
    User actor = userRepository.findByIdAndDeleted(userId, false);
    if (actor == null) return bad("Invalid requesting user");
    List<Task> tasks = taskRepository.findByClassIdAndClassName(institution.getId(), Institution.class.getName());
    if (tasks.stream().anyMatch(task -> !task.isCompleted() && !Boolean.TRUE.equals(task.getDeleted())
        && "Institution prioritisation".equals(task.getDescription()))) {
      return conflict("A priority change is already awaiting review");
    }
    User reviewer = chooseSupervisor(institution, actor.getId());
    if (reviewer == null) return conflict("No independent active supervisor is available");
    createPrioritisationTask(reviewer, Institution.class.getName(), institution.getId(), institution.getUuid(),
        prioritise ? "prioritise" : "de-prioritise", actor);
    return ok("Institution priority change requested");
  }

  @Transactional
  @CacheEvict(value = {"institutions", "institution_course", "tasks"}, allEntries = true)
  public ResponseEntity<?> approvePrioritisation(PrioritisationRequest request) {
    return decidePrioritisation(request, true);
  }

  @Transactional
  @CacheEvict(value = {"institutions", "institution_course", "tasks"}, allEntries = true)
  public ResponseEntity<?> rejectPrioritisation(PrioritisationRequest request) {
    return decidePrioritisation(request, false);
  }

  private ResponseEntity<?> decidePrioritisation(PrioritisationRequest request, boolean approve) {
    Institution institution = lockInstitution(request.getInstitutionId());
    if (institution == null) return bad("Invalid institution ID");
    Task task = taskRepository.findByIdAndDeletedAndCompleted(request.getTaskId(), false, false);
    String expectedUrl = "#/pages/institution-prioritisation?action="
        + (request.getPrioritise() ? "prioritise" : "de-prioritise") + "&uuid=" + institution.getUuid();
    if (task == null || !Institution.class.getName().equals(task.getClassName())
        || !institution.getId().equals(task.getClassId())
        || !"Institution prioritisation".equals(task.getDescription())
        || !expectedUrl.equals(task.getUrl())) {
      return conflict("Task is completed, invalid or does not match the requested priority change");
    }
    if (task.getUser() == null || !Objects.equals(task.getUser().getId(), request.getUserId())
        || task.getCreatedByUser() == null
        || !isIndependentActiveSupervisor(task.getUser(), task.getCreatedByUser().getId())) {
      return forbidden("Only the assigned independent supervisor may action this task");
    }
    if (approve) {
      if (!Arrays.asList(ApprovalStatusEnum.Approved, ApprovalStatusEnum.ProvisionalApproved).contains(institution.getStatus())
          || institution.isPrioritize() == request.getPrioritise()) {
        return conflict("Institution priority change is no longer valid; reject the task instead");
      }
      institution.setPrioritizedBy(task.getUser());
      institution.setPrioritize(request.getPrioritise());
      saveInstitution(institution);
    }
    task.setCompleted(true);
    task.setLastUpdateDate(new Date());
    taskRepository.save(task);
    return ok(approve ? "Institution prioritisation success" : "Institution prioritisation rejected");
  }

  private void createPrioritisationTask(
      User user, String className, Long classId, String uuid, String action, User createdBy) {

    Task task = new Task();
    task.setDescription("Institution prioritisation");
    task.setUrl(
        "#/pages/institution-prioritisation?action="
            .concat(String.valueOf(action))
            .concat("&uuid=")
            .concat(uuid));
    task.setUser(user);
    task.setCompleted(false);
    task.setImage("institution-reg.png");
    task.setCreateDate(new Date());
    task.setLastUpdateDate(new Date());
    task.setDeleted(false);
    task.setClassId(classId);
    task.setClassName(className);
    task.setObjective("Action the institution prioritisation request");
    task.setDeadline(AppUtility.addDaysToDate(new Date(), 15));
    task.setCreatedByUser(createdBy);
    taskRepository.save(task);
    sendPrioritisationEmailEmail(user);
  }

  public long countByStatus(ApprovalStatusEnum status) {
    return repository.countByStatus(status);
  }

  public Institution findByIdAndDeleted(Long id, boolean b) {
    return repository.findByIdAndDeleted(id, b);
  }
}
