import { latestNotificationProvider } from 'src/app/service/latest-notification.service';
import { Component } from "@angular/core";
import { ConfirmationService } from "primeng/api";
import { SessionService } from "src/app/service/session.service";

@Component({
    standalone: false,
  selector: "app-all-reported-institutions",
  templateUrl: "./all-reported-institutions.component.html",
  providers: [latestNotificationProvider, ConfirmationService],
})
export class AllReportedInstitutionsComponent {
  constructor(
    private sessionService: SessionService
  ) {}

  configs = {
    title: "All Reported Institutions",
    updateEnabled: false,
    viewInvestigator: true,
    viewReporter: true,
    serviceName:"find_all_reported_institution"
  };
}
