import { latestNotificationProvider } from 'src/app/service/latest-notification.service';
import { Component, ElementRef, Input, ViewChild } from "@angular/core";
import { Router } from "@angular/router";
import { ConfirmationService, MessageService, SelectItem } from "primeng/api";
import { Table } from "primeng/table";
import { LoginResponse } from "src/app/model/LoginResponse";
import { SessionService } from "src/app/service/session.service";
import { TertiaryVerifyService } from "src/app/service/tertiary-verify.service";

@Component({
    standalone: false,
  selector: 'app-reported-inst-view',
  templateUrl: './reported-inst-view.component.html',
  providers: [latestNotificationProvider, ConfirmationService],
})
export class ReportedInstViewComponent {
  @Input() configs: any;
  loading: boolean = true;
  displayInstDetails: boolean = false;
  displayInvestigatorDetails: boolean = false;
  displayReporterDetails: boolean = false;
  displayFeedbackDetails: boolean = false;
  displayInvestigationHistory: boolean = false;
  dataList: any;
  selectedInstitution: any;
  loginResponse: LoginResponse;
  selectedStatus: string;
  savingFeedback = false;
  feedbackDetails: string;
  statusList: SelectItem[];
  token: string;
  @ViewChild("filter") filter: ElementRef;
  @ViewChild("dt") table: Table;

  constructor(
    private sessionService: SessionService,
    private tertiaryVerifyService: TertiaryVerifyService,
    private messageService: MessageService,
    private router: Router,
    private confirmationService: ConfirmationService
  ) {}

  ngOnInit() {
    this.loadInstitutionDetails();
    this.statusList = [
      { label: "Submitted", value: "Submitted" },
      { label: "Under Investigation", value: "Under Investigation" },
      { label: "Investigation Pending", value: "Investigation Pending" },
      { label: "Closed", value: "Closed" },
    ];
  }

  loadInstitutionDetails() {
    this.loading = true;
    this.loginResponse = this.sessionService.getLoginObject();
    this.token = this.loginResponse.token;
    this.tertiaryVerifyService
      .tertiaryGenericGet(this.token, this.configs.serviceName)
      .subscribe(
        (response) => {
          this.dataList = response;
          this.loading = false;
        },
        (error) => {
          console.error("Fetch user details error:", error);
          this.loading = false;
          if (error.status === 402 || error.status === 403) {
            this.router.navigate(["/access"]);
          } else {
            this.router.navigate(["/error"]);
          }
        }
      );
  }

  submitFeedback() {
    if (this.savingFeedback) return;

    if (this.selectedStatus == undefined || this.selectedStatus == null) {
      this.messageService.add({
        key: "tst",
        severity: "warn",
        summary: "Required information",
        detail: "Please select status",
      });
    } else if (
      !this.feedbackDetails?.trim() || this.feedbackDetails.length > 5000
    ) {
      this.messageService.add({
        key: "tst",
        severity: "warn",
        summary: "Required information",
        detail: "Please enter feedback details",
      });
    } else {

      const request = {
        reportedInstitutionId: this.selectedInstitution.id,
        feedbackDetails: this.feedbackDetails.trim(),
        status: this.selectedStatus.toString().replace(/\s/g, ''),
      };

      this.savingFeedback = true;

      this.tertiaryVerifyService
        .tertiaryGenericPost(
          request,
          this.sessionService.getLoginObject().token,
          "save_investigation"
        )
        .subscribe(
          (response) => {
            this.savingFeedback = false;
            this.messageService.add({
              key: "tst",
              severity: "info",
              summary: "Success",
              detail: "Investigation feedback submitted successfully",
            });
            this.loadInstitutionDetails();
            this.displayFeedbackDetails = false;
          },
          (error) => {
            this.savingFeedback = false;
            if ([400, 403, 409].includes(error.status)) {
              this.messageService.add({
                key: "tst",
                severity: "warn",
                summary: "Error",
                detail: error.error?.message || "Unable to submit feedback",
              });
            } else {
              this.messageService.add({
                key: "tst",
                severity: "error",
                summary: "Error",
                detail:
                  "Sorry, our service is currently unavailable. Our team is working to fix the issue. Please try again later.",
              });
            }
          }
        );
    }
  }

  clear(table: Table) {
    table.clear();
    this.filter.nativeElement.value = "";
  }

  showInvestigatorDialog(data: any) {
    this.selectedInstitution = data;
    this.displayInvestigatorDetails = true;
  }

  showIReporterDialog(data: any) {
    this.selectedInstitution = data;
    this.displayReporterDetails = true;
  }

  showInstDetailsDialog(data: any) {
    this.selectedInstitution = data;
    this.displayInstDetails = true;
  }

  showFeedbackDialog(data: any) {
    this.selectedInstitution = data;
    this.displayFeedbackDetails = true;
    this.selectedStatus = data.status;
    this.feedbackDetails = "";
    this.statusList = ["Submitted", "Under Investigation", "Investigation Pending", "Closed"]
      .filter(status => status !== "Submitted" || data.status === "Submitted")
      .map(status => ({label: status, value: status}));
  }

  showInvestigationFeedback(data: any){
    this.selectedInstitution = data;
    this.displayInvestigationHistory = true;
  }
}
