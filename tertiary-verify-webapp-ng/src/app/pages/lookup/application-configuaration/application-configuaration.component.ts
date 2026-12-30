import { latestNotificationProvider } from 'src/app/service/latest-notification.service';
import { Component, ElementRef, OnInit, ViewChild } from "@angular/core";
import { FormControl, Validators } from "@angular/forms";
import { Router } from "@angular/router";
import { ConfirmationService, MessageService } from "primeng/api";
import { Table } from "primeng/table";
import { LoginResponse } from "src/app/model/LoginResponse";
import { SessionService } from "src/app/service/session.service";
import { TertiaryVerifyService } from "src/app/service/tertiary-verify.service";

@Component({
    standalone: false,
  selector: "app-application-configuaration",
  templateUrl: "./application-configuaration.component.html",
  providers: [latestNotificationProvider, ConfirmationService],
})
export class ApplicationConfiguarationComponent {
  loading: boolean = true;
  dataList: any;
  updateRequest: any;
  loginResponse: LoginResponse;
  token: string;
  @ViewChild("filter") filter: ElementRef;
  @ViewChild("dt") table: Table;

  valueControl = new FormControl("", [Validators.required]);
  codeControl = new FormControl("", [Validators.required]);

  constructor(
    private sessionService: SessionService,
    private tertiaryVerifyService: TertiaryVerifyService,
    private messageService: MessageService,
    private router: Router,
    private confirmationService: ConfirmationService,
    private elementRef: ElementRef
  ) {}

  ngOnInit() {
    this.clearData();

    this.loginResponse = this.sessionService.getLoginObject();
    this.token = this.loginResponse.token;
    this.loadData();
  }

  loadData() {
    this.tertiaryVerifyService
      .lookupGenericGet(this.token, "find_all_app_configs")
      .subscribe(
        (response) => {
          this.dataList = response;
          this.loading = false;
          console.info("Data List: ", this.dataList);
        },
        (error) => {
          console.error("Fetch user details error:", error);
          if (error.status === 402) {
            this.router.navigate(["/access"]);
          } else {
            this.router.navigate(["/error"]);
          }
        }
      );
  }

  clearData() {
    this.updateRequest = {
      id: "",
      value: "",
      code: "",
    };
    this.valueControl = new FormControl("", [Validators.required]);
    this.codeControl = new FormControl("", [Validators.required]);
  }

  clear(table: Table) {
    table.clear();
    this.filter.nativeElement.value = "";
  }

  saveData() {
    this.tertiaryVerifyService
      .lookupGenericPost(
        this.updateRequest,
        this.sessionService.getLoginObject().token,
        "save_app_config"
      )
      .subscribe(
        (response) => {
          this.messageService.add({
            key: "tst",
            severity: "info",
            summary: "Success",
            detail: "App config saved successfully",
          });

          this.clearData();
          this.loadData();
        },
        (error) => {
          console.error("Error: ", error);
          let errorMssg = error.error.message;
          if (errorMssg == null || errorMssg == undefined) {
            errorMssg =
              "Sorry, our service is currently unavailable. Our team is working to fix the issue. Please try again later.";
          }
          this.messageService.add({
            key: "tst",
            severity: "error",
            summary: "Error",
            detail: errorMssg,
          });
        }
      );
  }

  updateData(data: any) {
    this.scrollToComponent();
    this.updateRequest = {
      id: data.id,
      value: data.value,
      code: data.code,
    };
  }

  scrollToComponent() {
    const element = this.elementRef.nativeElement.querySelector("#mainForm");
    if (element) {
      element.scrollIntoView({ behavior: "smooth" });
    }
  }

  deleteData(event: Event, data: any) {
    console.info("Delete Data: ", data);
    this.confirmationService.confirm({
      key: "confirm2",
      target: event.currentTarget as EventTarget,
      message: "Are you sure that you want delete this record?",
      icon: "pi pi-exclamation-triangle",
      accept: () => {
        this.tertiaryVerifyService
          .lookupGenericDelete(
            this.sessionService.getLoginObject().token,
            "delete_app_config/" + data.id
          )
          .subscribe(
            (response) => {
              this.messageService.add({
                key: "tst",
                severity: "warn",
                summary: "Deleted",
                detail: "The record has been deleted.",
              });
              this.clearData();
              this.loadData();
            },
            (error) => {
              console.error("Error: ", error);
              let errorMssg = error.error.message;
              if (errorMssg == null || errorMssg == undefined) {
                errorMssg =
                  "Sorry, our service is currently unavailable. Our team is working to fix the issue. Please try again later.";
              }
              this.messageService.add({
                key: "tst",
                severity: "error",
                summary: "Error",
                detail: errorMssg,
              });
            }
          );
      },
      reject: () => {
        //Rejected
      },
    });
  }
}
