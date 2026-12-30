package com.tertiary.verify.controllers;

import com.tertiary.verify.data_model.model.beans.*;
import com.tertiary.verify.service.*;
import com.tertiary.verify.security.services.impl.UserDetailsImpl;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.ResponseEntity;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.core.parameters.P;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

import javax.validation.Valid;
import java.util.List;

@CrossOrigin(origins = "*", maxAge = 3600)
@RestController
@RequestMapping("/api/tertiary_verify")
public class TertiaryVerifyController {
    private static final Logger LOGGER = LoggerFactory.getLogger(TertiaryVerifyController.class);
   @Autowired private InstitutionService institutionService;
   @Autowired private TaskService taskService;
   @Autowired private InstitutionCourseService institutionCourseService;
   @Autowired private AddressService addressService;
   @Autowired private InstitutionRejectReasonService institutionRejectReasonService;
   @Autowired private InvestigationService investigationService;
   @Autowired private ReportService reportService;
   @Autowired private TertiaryVerifyService tertiaryVerifyService;
   @Autowired private StatisticService statisticService;

    @GetMapping("/find_accredited_courses")
    public ResponseEntity<?> accreditedCourses() {
        LOGGER.info("Find accredited courses....");
        return tertiaryVerifyService.findAccreditedCourses();
    }

    @GetMapping("/find_all_courses")
    public ResponseEntity<?> allCourses() {
        return tertiaryVerifyService.findAllCourses();
    }

    @GetMapping("/find_accredited_institutions")
    public ResponseEntity<?> findAccreditedInstitutions() {
        return tertiaryVerifyService.findAccreditedInst();
    }

    @GetMapping("/find_all_institutions")
    public ResponseEntity<?> findAllInstitutions() {
        return tertiaryVerifyService.findAllInstitutions();
    }

    @PreAuthorize("hasRole('ADMIN') or hasRole('SPVS')")
    @GetMapping("/find_all_institution_details")
    public ResponseEntity<?> findAllInstitutionDetails() {
        LOGGER.info("Find all institutions details...");
        return tertiaryVerifyService.findAllInstitutionDetails();
    }

    @PreAuthorize("hasRole('USER')")
    @GetMapping("/dashboard_cards_report")
    public ResponseEntity<?> getDashboardCardsReport() {
        LOGGER.info("Getting dashboard cards report...");
        return reportService.dashboardCardsReport();
    }

    @PreAuthorize("hasRole('ADMIN')")
    @GetMapping("/find_all_mailLogs")
    public ResponseEntity<?> findAllMailLogs() {
        LOGGER.info("Find all mail logs...");
        return reportService.findAllMailLogs();
    }

    @PreAuthorize("hasRole('ADMIN')")
    @GetMapping("/find_pending_email")
    public ResponseEntity<?> findPendingEmail() {
        LOGGER.info("Find all pending emails...");
        return reportService.findPendingEmail();
    }

    @PreAuthorize("hasRole('ADMIN') or (hasRole('USER') and #id == principal.id)")
    @GetMapping("/find_task_chart/{userId}")
    public ResponseEntity<?> findTaskChart(@P("id") @PathVariable("userId") Long userId) {
        LOGGER.info("Finding task chart data...");
        return reportService.taskChart(userId);
    }

    // @PreAuthorize("hasRole('USER')")
    @GetMapping("/get_chart_stats_data_for_year/{year}")
    public ResponseEntity<?> getChartStatsDataForYear(@PathVariable("year") int year) {
        return reportService.getChartStatsDataForYear(year);
    }

    @PreAuthorize("hasRole('ADMIN') or (hasRole('SPVS') and #id == principal.id)")
    @GetMapping("/find_pending_approval_institution_details/{id}")
    public ResponseEntity<?> findPendingApprovalInstitutionDetails(@P("id") @PathVariable("id") Long id) {
        LOGGER.info("Finding all pending approval. User ID ID {}", id);
        return tertiaryVerifyService.findPendingApprovalInstitution(id);
    }

    @PostMapping("/contact_us")
    public ResponseEntity<?> contactUs(@Valid @RequestBody ContactUsRequest request) {
        return tertiaryVerifyService.emitContactUsMessage(request);
    }

    @PostMapping("/report_bogus_course")
    public ResponseEntity<?> reportBogusCourse(@Valid @RequestBody ReportCourseRequest request) {
        return tertiaryVerifyService.emitReportBogusCourseMessage(request);
    }

    @PostMapping("/report_bogus_institution")
    public ResponseEntity<?> reportBogusInstitution(
            @Valid @RequestBody ReportInstitutionRequest request) {
        return tertiaryVerifyService.emitReportBogusInstMessage(request);
    }

    @PreAuthorize("(hasRole('ADMIN')) and #request.creatorUserID == principal.id")
    @PostMapping("/register_institution")
    public ResponseEntity<?> registerInstitution(
            @P("request") @Valid @RequestBody RegisterInstitutionRequest request) {
        return tertiaryVerifyService.emitRegisterInstMessage(request);
    }

    @PreAuthorize("(hasRole('ADMIN') or hasRole('SPVS')) and #request.creatorUserID == principal.id")
    @PostMapping("/update_institution")
    public ResponseEntity<?> updateInstitution(
            @P("request") @Valid @RequestBody RegisterInstitutionRequest request) {
        return tertiaryVerifyService.updateInstitution(request);
    }

    @PostMapping("/save_statistic")
    public ResponseEntity<?> saveStatistic(@Valid @RequestBody StatisticRequest request) {
        return tertiaryVerifyService.emitStatisticEvent(request);
    }

    @PreAuthorize("hasRole('ADMIN') or hasRole('SPVS')")
    @PostMapping("/update_accreditation_start_date")
    public ResponseEntity<?> updateAccreditationStartDate(
            @Valid @RequestBody UpdateAccreStartDateRequest request, @AuthenticationPrincipal UserDetailsImpl actor) {
        LOGGER.info("update accreditation start dateRequest: {}", request);
        return institutionService.updateAccreditationStartDate(request, actor.getId());
    }

    @PreAuthorize("hasRole('ADMIN') or hasRole('SPVS')")
    @PostMapping("/update_institution_status")
    public ResponseEntity<?> updateInstitutionStatus(
            @Valid @RequestBody UpdateStatusRequest request, @AuthenticationPrincipal UserDetailsImpl actor) {
        LOGGER.info("Update institution status request: {}", request);
        return institutionService.updateInstitutionStatus(request, actor.getId());
    }

    @PreAuthorize("hasRole('ADMIN') or hasRole('SPVS')")
    @PostMapping("/save_institution_course")
    public ResponseEntity<?> saveInstitutionCourse(
            @Valid @RequestBody InstitutionCourseRequest request) {
        LOGGER.info("Institution Course Request: {}", request);
        return institutionService.saveInstitutionCourse(request);
    }

    @PreAuthorize("(hasRole('ADMIN') or hasRole('SPVS')) and #request.userId == principal.id")
    @PostMapping("/confirm_institution_details")
    public ResponseEntity<?> confirmInstitutionDetails(
            @P("request") @Valid @RequestBody ConfirmInstDetailsRequest request) {
        LOGGER.info("Confirm Institution Details Request: {}", request);
        return institutionService.confirmInstitutionDetails(request);
    }

    @PreAuthorize("(hasRole('ADMIN') or hasRole('SPVS')) and #request.userId == principal.id")
    @PostMapping("/prioritise_institution")
    public ResponseEntity<?> prioritizeInstitution(
            @P("request") @Valid @RequestBody PrioritizeInstitutionRequest request) {
        LOGGER.info("Prioritise institution Institution. Request: {}", request);
        return institutionService.prioritizeInstitution(request);
    }

    @PreAuthorize("(hasRole('ADMIN') or hasRole('SPVS')) and #request.userId == principal.id")
    @PostMapping("/deprioritise_institution")
    public ResponseEntity<?> deprioritizeInstitution(
            @P("request") @Valid @RequestBody DeprioritizeInstitutionRequest request) {
        LOGGER.info("Deprioritise institution Institution. Request: {}", request);
        return institutionService.deprioritizeInstitution(request);
    }

    @PreAuthorize("(hasRole('SPVS')) and #request.userId == principal.id")
    @PostMapping("/approve_prioritisation")
    public ResponseEntity<?> approvePrioritisation(
            @P("request") @Valid @RequestBody PrioritisationRequest request) {
        LOGGER.info("Approve Prioritisation. Request: {}", request);
        return institutionService.approvePrioritisation(request);
    }

    @PreAuthorize("(hasRole('SPVS')) and #request.userId == principal.id")
    @PostMapping("/reject_prioritisation")
    public ResponseEntity<?> rejectPrioritisation(@P("request") @Valid @RequestBody PrioritisationRequest request) {
        LOGGER.info("Reject Prioritisation. Request: {}", request);
        return institutionService.rejectPrioritisation(request);
    }

    @PreAuthorize("hasRole('ADMIN') or hasRole('SPVS')")
    @DeleteMapping("/delete_institution_course/{id}")
    public ResponseEntity<?> deleteInstitutionCourse(@PathVariable("id") Long id) {
        LOGGER.info("Deleting Institution Course, ID: {}", id);
        return institutionCourseService.deleteInstitutionCourse(id);
    }

    @GetMapping("/find_institution_course/{id}")
    public List<CourseBean> findInstitutionCourse(@PathVariable("id") Long id) {
        LOGGER.info("Find Institution Course. Institution ID {}", id);
        return tertiaryVerifyService.findInstitutionCourseList(id);
    }

    @GetMapping("/find_institution_course_details/{id}")
    public List<InstitutionCourseDetails> findInstitutionCourseDetails(@PathVariable("id") Long id) {
        LOGGER.info("Find Institution Course. Institution ID {}", id);
        return tertiaryVerifyService.findInstitutionCourseDetailsList(id);
    }

    @PreAuthorize("hasRole('ADMIN') or hasRole('SPVS')")
    @GetMapping("/find_institution_reject_reasons/{id}")
    public ResponseEntity<?> findInstitutionRejectReasons(@PathVariable("id") Long id) {
        LOGGER.info("Find institution reject reasons. ID: {}", id);
        return institutionRejectReasonService.findByInstitutionId(id);
    }

    // Investigators can only read their own assignments. Preserve administrative access.
    @PreAuthorize("hasRole('ADMIN') or hasRole('SPVS') or (hasRole('INV') and #id == principal.id)")
    @GetMapping("/find_open_reported_institution/{userId}")
    public List<ReportedInstitutionDetails> findOpenReportedInstitution(
            @P("id") @PathVariable("userId") Long id) {
        LOGGER.info("Find Reported Institution By User ID {}", id);
        return tertiaryVerifyService.findByInvestigatorOpenInstitution(id);
    }

    @PreAuthorize("hasRole('ADMIN') or hasRole('SPVS')")
    @GetMapping("/find_all_reported_institution")
    public List<ReportedInstitutionDetails> findAllReportedInstitution() {
        LOGGER.info("Find All Reported Institution");
        return tertiaryVerifyService.findAllReportedInstitutionDetails();
    }

    @GetMapping("/find_reported_institution/{refNumber}")
    public ReportedInstitutionDTO findReportedInstitution(
            @PathVariable("refNumber") String refNumber) {
        return tertiaryVerifyService.findReportedInst(refNumber);
    }

    @PreAuthorize("hasRole('ADMIN') or hasRole('INV') or hasRole('SPVS')")
    @GetMapping("/find_institution_by_id/{id}")
    public InstitutionDetails findInstitutionByID(@PathVariable("id") Long id) {
        LOGGER.info("Find institution by ID. ID: {}", id);
        return tertiaryVerifyService.findInstitutionDetailsById(id);
    }

    @PreAuthorize("hasRole('ADMIN') or (hasRole('USER') and #id == principal.id)")
    @GetMapping("/find_tasks_by_user_id/{userId}")
    public List<TaskResponse> findTasksByUserID(@P("id") @PathVariable("userId") Long id) {
        return taskService.findUserTasks(id);
    }

    @PreAuthorize("hasRole('USER')")
    @GetMapping("/count_stats_by_title_for_year/{year}")
    public List<StatisticCountResponse> countStatsByTitleForYear(@PathVariable("year") int year) {
        return statisticService.countByTitleForYear(year);
    }

    @PreAuthorize("hasRole('USER')")
    @GetMapping("/get_monthly_data_for_year/{year}")
    public List<MonthlyStatsResponse> getMonthlyDataForYear(@PathVariable("year") int year) {
        return statisticService.getMonthlyDataForYear(year);
    }

    @PreAuthorize("hasRole('USER')")
    @GetMapping("/count_stats_by_title_for_month/{month}")
    public ResponseEntity<?> countStatsByTitleForMonth(@PathVariable("month") int month) {
        try { return ResponseEntity.ok(statisticService.countByTitleForMonth(month)); }
        catch (ResponseStatusException e) { return ResponseEntity.status(e.getStatus()).body(new MessageResponse(false,e.getReason(),null)); }
    }

    @PreAuthorize("hasRole('USER')")
    @GetMapping("/count_stats_by_title_for_day/{date}")
    public ResponseEntity<?> countStatsByTitleForDay(@PathVariable("date") String date) {
        try { return ResponseEntity.ok(statisticService.countByTitleForDay(date)); }
        catch (ResponseStatusException e) { return ResponseEntity.status(e.getStatus()).body(new MessageResponse(false,e.getReason(),null)); }
    }

    @PreAuthorize("hasRole('USER')")
    @GetMapping("/get_bar_graph_stats_data_for_month/{month}")
    public ResponseEntity<?> getBarGraphStatsDataForMonth(@PathVariable("month") int month) {
        try { return reportService.getBarGraphStatsDataForMonth(month); }
        catch (ResponseStatusException e) { return ResponseEntity.status(e.getStatus()).body(new MessageResponse(false,e.getReason(),null)); }
    }

    @PreAuthorize("hasRole('USER')")
    @GetMapping("/get_bar_graph_stats_data_for_year/{year}")
    public ResponseEntity<?> getBarGraphStatsDataForYear(@PathVariable("year") int year) {
        return reportService.getBarGraphStatsDataForYear(year);
    }

    @PreAuthorize("hasRole('USER')")
    @GetMapping("/get_bar_graph_stats_data_for_date/{date}")
    public ResponseEntity<?> getBarGraphStatsSataForDate(@PathVariable("date") String date) {
        try { return reportService.getBarGraphStatsSataForDate(date); }
        catch (ResponseStatusException e) { return ResponseEntity.status(e.getStatus()).body(new MessageResponse(false,e.getReason(),null)); }
    }

    @PreAuthorize("hasRole('ADMIN') or hasRole('INV') or hasRole('SPVS')")
    @GetMapping("/find_institution_by_uuid/{uuid}")
    public InstitutionDetails findInstitutionByID(@PathVariable("uuid") String uuid) {
        return tertiaryVerifyService.findInstitutionDetailsByUUId(uuid);
    }

    @PreAuthorize("hasRole('ADMIN') or hasRole('SPVS')")
    @PostMapping("/save_institution_address")
    public ResponseEntity<?> updateInstitutionAddress(
            @Valid @RequestBody InstitutionAddressRequest request) {
        LOGGER.info("Updating address details, Request: {}", request);
        return addressService.saveAddress(request);
    }

    @PreAuthorize("(hasRole('SPVS')) and #request.userId == principal.id")
    @PostMapping("/approve_institution")
    public ResponseEntity<?> approveInstitution(
            @P("request") @Valid @RequestBody ApproveInstitutionRequest request) {
        LOGGER.info("Approving institution, Request: {}", request);
        return institutionService.approveInstitution(request);
    }

    @PreAuthorize("(hasRole('SPVS')) and #request.userId == principal.id")
    @PostMapping("/reject_institution")
    public ResponseEntity<?> rejectInstitution(@P("request") @Valid @RequestBody RejectInstitutionRequest request) {
        LOGGER.info("Rejecting institution, Request: {}", request);
        return institutionService.rejectInstitution(request);
    }

    @PreAuthorize("hasRole('INV')")
    @PostMapping("/save_investigation")
    public ResponseEntity<?> saveInvestigation(@Valid @RequestBody InvestigationRequest request,
            @AuthenticationPrincipal UserDetailsImpl investigator) {
        LOGGER.info("Save investigation for report ID: {}", request.getReportedInstitutionId());
        return investigationService.saveInvestigation(request, investigator.getId());
    }

    @PreAuthorize("hasRole('ADMIN')")
    @DeleteMapping("/delete_institution/{id}")
    public ResponseEntity<?> deleteInstitution(@PathVariable("id") Long id) {
        LOGGER.info("Deleting Institution, ID: {}", id);
        return tertiaryVerifyService.deleteInstitution(id);
    }

    @PreAuthorize("hasRole('ADMIN') or hasRole('SPVS')")
    @DeleteMapping("/delete_address/{id}")
    public ResponseEntity<?> deleteAddressByID(@PathVariable("id") Long id) {
        LOGGER.info("Deleting address, ID: {}", id);
        return addressService.deleteAddressByID(id);
    }

    @PreAuthorize("hasRole('USER') or hasRole('ADMIN') or hasRole('SPVS')")
    @PostMapping("/update_image")
    public ResponseEntity<MessageResponse> updateImage(
            @Valid @RequestBody UpdatedImageRequest request,
            @AuthenticationPrincipal UserDetailsImpl actor) {
        boolean institutionEditor = actor.getAuthorities().stream()
                .anyMatch(role -> role.getAuthority().equals("ROLE_ADMIN") || role.getAuthority().equals("ROLE_SPVS"));
        if (request.getImageType() == ImageType.USER_PROFILE_IMAGE && !actor.getId().equals(request.getId())
                || request.getImageType() == ImageType.INSTITUTION_IMAGE && !institutionEditor) {
            return ResponseEntity.status(HttpStatus.FORBIDDEN).body(new MessageResponse(false, "Access denied", null));
        }
        return tertiaryVerifyService.updateImage(request);
    }

    @PreAuthorize("hasRole('ADMIN') or hasRole('SPVS')")
    @PostMapping("/update_institution_image")
    public ResponseEntity<MessageResponse> updateInstitutionImage(
            @Valid @RequestBody InstitutionImageRequest request) {
        return institutionService.updateInstitutionImage(request);
    }

    @GetMapping("/institution_image/{id}")
    public ResponseEntity<byte[]> getInstitutionImage(@PathVariable("id") Long id) {
        return institutionService.getPublicInstitutionImage(id);
    }

    @PreAuthorize("hasRole('ADMIN')")
    @GetMapping("/find_app_config_value/{code}")
    public ResponseEntity<?> findAppConfigValueByCode(@PathVariable("code") String code) {
        return tertiaryVerifyService.findAppConfigValueByCode(code);
    }

    @GetMapping("/get_welcome_data")
    public WelcomeDataResponse getWelcomeData() {
        return tertiaryVerifyService.getWelcomeData();
    }

}
