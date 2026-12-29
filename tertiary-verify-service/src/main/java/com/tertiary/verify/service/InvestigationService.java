package com.tertiary.verify.service;

import com.tertiary.verify.data_model.model.beans.InvestigationRequest;
import com.tertiary.verify.data_model.model.beans.MessageResponse;
import com.tertiary.verify.data_model.model.entities.Investigation;
import com.tertiary.verify.data_model.model.entities.ReportedInstitutions;
import com.tertiary.verify.data_model.model.entities.enums.ReportedInstitutionsStatus;
import org.springframework.transaction.annotation.Transactional;
import com.tertiary.verify.data_model.model.repositories.InvestigationRepository;
import com.tertiary.verify.framework.AbstractService;
import java.util.Date;
import java.util.List;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.cache.annotation.CacheEvict;
import org.springframework.cache.annotation.Cacheable;
import org.springframework.http.ResponseEntity;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

@Service
public class InvestigationService extends AbstractService {

  private static final Logger LOGGER = LoggerFactory.getLogger(InvestigationService.class);
  @Autowired public ReportedInstitutionsService reportedInstitutionsService;
  @Autowired InvestigationRepository repository;

  @CacheEvict(value = "investigations", allEntries = true)
  public void saveInvestigation(Investigation investigation) {
    if (investigation.getId() == null) {
      investigation.setCreateDate(new Date());
    } else {
      investigation.setLastUpdateDate(new Date());
    }
    repository.save(investigation);
  }

  @CacheEvict(value = "investigations", allEntries = true)
  public void deleteInvestigation(Investigation investigation) {
    investigation.setDeleted(true);
    repository.save(investigation);
  }

  @Cacheable("investigations")
  public List<Investigation> findAllInvestigations() {
    return repository.findAll();
  }

  public Investigation findById(Long parseLong) {
    return repository.findByIdAndDeleted(parseLong, false);
  }

  @Transactional
  @CacheEvict(value = {"reported_institutions", "investigations"}, allEntries = true)
  public ResponseEntity<?> saveInvestigation(InvestigationRequest request, Long investigatorId) {
    ReportedInstitutions reportedInstitutions =
        reportedInstitutionsService.findByIdForUpdate(request.getReportedInstitutionId());
    if (reportedInstitutions == null || Boolean.TRUE.equals(reportedInstitutions.getDeleted())) {
      LOGGER.error("Invalid Reported Institution ID :{} ", request.getReportedInstitutionId());
      return ResponseEntity.badRequest()
          .body(new MessageResponse(false, "Invalid Reported Institution ID", null));
    }
    // A signed investigator token may only change reports assigned to that investigator.
    if (reportedInstitutions.getInvestigator() == null
        || !reportedInstitutions.getInvestigator().getId().equals(investigatorId)) {
      return ResponseEntity.status(HttpStatus.FORBIDDEN)
          .body(new MessageResponse(false, "Report is not assigned to this investigator", null));
    }
    if (reportedInstitutions.getStatus() == ReportedInstitutionsStatus.Closed) {
      return ResponseEntity.status(HttpStatus.CONFLICT)
          .body(new MessageResponse(false, "This report is already closed", null));
    }
    if (reportedInstitutions.getStatus() != ReportedInstitutionsStatus.Submitted
        && request.getStatus() == ReportedInstitutionsStatus.Submitted) {
      return ResponseEntity.badRequest()
          .body(new MessageResponse(false, "An investigation already in progress cannot return to Submitted", null));
    }
    // Validate before changing status; rollback both changes if saving the feedback fails.
    if (request.getFeedbackDetails() == null || request.getFeedbackDetails().trim().isEmpty()
        || request.getFeedbackDetails().length() > 5000 || request.getStatus() == null) {
      return ResponseEntity.badRequest()
          .body(new MessageResponse(false, "Please provide a status and valid feedback (up to 5000 characters)", null));
    }
    reportedInstitutions.setStatus(request.getStatus());
    reportedInstitutionsService.saveReportedInstitutions(reportedInstitutions);

    Investigation investigation = new Investigation();
    investigation.setReportedInstitution(reportedInstitutions);
    investigation.setDescription(request.getFeedbackDetails().trim());
    investigation.setDeleted(false);
    saveInvestigation(investigation);

    return ResponseEntity.ok()
        .body(new MessageResponse(true, "Investigation feedback saved", null));
  }
}
