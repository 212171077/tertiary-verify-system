import { imageUploadErrorMessage, prepareImageUpload } from 'src/app/utilities/image-upload';
import { institutionImageSource } from 'src/app/utilities/institution-image';
import { latestNotificationProvider } from 'src/app/service/latest-notification.service';
import { Component, DestroyRef } from "@angular/core";
import { takeUntilDestroyed } from "@angular/core/rxjs-interop";
import { FormControl, Validators } from "@angular/forms";
import { Router } from "@angular/router";
import { ConfirmationService, MenuItem, MessageService } from "primeng/api";
import { DropDown } from "src/app/model/DropDown";
import { InstitutionDetails } from "src/app/model/InstitutionDetails";
import { SessionService } from "src/app/service/session.service";
import { TertiaryVerifyService } from "src/app/service/tertiary-verify.service";

// Custom validator function
function validLinkOrEmpty(control: FormControl) {
  const value = control.value;

  // Allow blank/empty or null values
  if (!value) {
    return null;
  }

  // Check if the value is a valid URL
  const urlPattern = /^(https?|ftp):\/\/[^\s/$.?#].[^\s]*$/i;
  return urlPattern.test(value) ? null : { invalidLink: true };
}

@Component({
    standalone: false,
  selector: "app-institution-details",
  templateUrl: "./institution-details.component.html",
  providers: [latestNotificationProvider, ConfirmationService],
})
export class InstitutionDetailsComponent {
  readonly institutionImageSource = institutionImageSource;
  optionItems: MenuItem[];
  showRejectReasonsPopup = false;
  showUpdateStartDatePopup = false;
  startDate?: Date;
  uploadingImage = false;
  updateLoading: boolean;
  updateStartLoading: boolean;
  updateInstDetails: any;
  rejectReasonList: any;
  manageInstDetails: InstitutionDetails;
  institutionTypeControl = new FormControl<DropDown | null>(null, [Validators.required]);
  accreditationNumberControl = new FormControl("", [Validators.required]);
  institutionNameControl = new FormControl("", [
    Validators.required,
    Validators.pattern(/^(?=.*[a-zA-Z])(?!\d+$).{2,}$/),
    Validators.minLength(1),
    Validators.maxLength(100),
  ]);

  contactNumberControl = new FormControl("", [Validators.required]);

  alternativeContactNumberControl = new FormControl("", [Validators.required]);

  emailControl = new FormControl("", [Validators.required, Validators.email]);

  applyLinkControl = new FormControl("", [validLinkOrEmpty]);
  constructor(
    private sessionService: SessionService,
    private tertiaryVerifyService: TertiaryVerifyService,
    private messageService: MessageService,
    private confirmationService: ConfirmationService,
    private router: Router,
    private destroyRef: DestroyRef,
  ) {}

  ngOnInit() {
    this.loadInstitutionDetailsData();
    this.prepareOptionItems();
  }

  loadInstitutionDetailsData() {
    this.tertiaryVerifyService.manageInstDetails$.pipe(takeUntilDestroyed(this.destroyRef)).subscribe(data => {
      this.manageInstDetails = data?.id ? data : null;
      if (this.manageInstDetails) this.resetInstitutionForm();
    });
  }

  resetInstitutionForm() {
    const data = this.manageInstDetails;
    this.updateInstDetails = {
      ...data,
      accreditationStartDate: data.accreditationStartDate ? new Date(data.accreditationStartDate) : null,
      accreditationEndDate: data.accreditationEndDate ? new Date(data.accreditationEndDate) : null,
    };
    this.institutionTypeControl.reset(this.findSelectedOption(data.institutionTypeList));
    this.accreditationNumberControl.reset(data.accreditationNumber || "");
    this.institutionNameControl.reset(data.institutionName || "");
    this.contactNumberControl.reset(data.contactNumber || "");
    this.alternativeContactNumberControl.reset(data.alternativeContactNumber || "");
    this.emailControl.reset(data.email || "");
    this.applyLinkControl.reset(data.applyLink || "");
  }

  prepareOptionItems() {
    this.optionItems = [
      {
        label: "Prioritise",
        icon: "pi pi-verified",
        command: () => {
          this.prioritizeInstitution();
        },
      },
      {
        label: "Deprioritise",
        icon: "pi pi-times-circle",
        command: () => {
          this.deprioritizeInstitution();
        },
      },
      {
        label: "Reject Reasons",
        icon: "pi pi-thumbs-down",
        command: () => {
          this.viewRejectReasons();
        },
      },
      {
        label: "Update Start Date",
        icon: "pi pi-calendar-plus",
        command: () => {
          this.showUpdateStartDateDialog();
        },
      },
      {
        label: "Change to expired",
        icon: "pi pi-times-circle",
        command: () => {
          this.updateExpiredInst();
        },
      },
    ];
  }

  viewRejectReasons() {
    this.tertiaryVerifyService
      .tertiaryGenericGet(
        this.sessionService.getLoginObject().token,
        "find_institution_reject_reasons/" + this.updateInstDetails.id
      )
      .subscribe(
        (response) => {
          this.rejectReasonList = response;
          this.showRejectReasonsPopup = true;
        },
        (error) => {
          this.messageService.add({
            key: "tst",
            severity: "error",
            summary: "Error",
            detail:
              "Sorry, our service is currently unavailable. Our team is working to fix the issue. Please try again later.",
          });
        }
      );
  }

  updateStartDate() {
    this.updateStartLoading = true;
    const request = {
      institutionId: this.updateInstDetails.id,
      startDate: this.startDate,
    };

    if (this.startDate != undefined && this.startDate != null) {
      this.tertiaryVerifyService
        .tertiaryGenericPost(
          request,
          this.sessionService.getLoginObject().token,
          "update_accreditation_start_date"
        )
        .subscribe(
          (response) => {
            this.messageService.add({
              key: "tst",
              severity: "info",
              summary: "Success",
              detail: "Accreditation start date updated",
            });
            this.showUpdateStartDatePopup = false;
            this.updateStartLoading= false;
            this.refreshInstitution();
          },
          (error) => {
            this.updateStartLoading= false;
            console.error("Error: ", error);
            if (error.status == 400) {
              this.messageService.add({
                key: "tst",
                severity: "warn",
                summary: "Error",
                detail: error.error.message,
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
    } else {
      this.messageService.add({
        key: "tst",
        severity: "warn",
        summary: "Success",
        detail: "Please select accreditation start date",
      });
      this.updateStartLoading= false;
    }
  }

  showUpdateStartDateDialog() {
    this.confirmationService.confirm({
      key: "confirm1",
      message:
        "After this action, the institution will be verified. Are you sure you want to continue?",
      accept: () => {
        this.startDate = this.updateInstDetails.accreditationStartDate;
        this.showUpdateStartDatePopup = true;
      },
      reject: () => {
        //Rejected
      },
    });
  }

  prioritizeInstitution() {
    this.confirmationService.confirm({
      key: "confirm1",
      message: "Are you sure you want prioritise this institution?",
      accept: () => {
        const request = {
          uuid: this.updateInstDetails.uuid,
          userId: this.sessionService.getLoginObject().id,
        };

        this.tertiaryVerifyService
          .tertiaryGenericPost(
            request,
            this.sessionService.getLoginObject().token,
            "prioritise_institution"
          )
          .subscribe(
            (response) => {
              this.messageService.add({
                key: "tst",
                severity: "info",
                summary: "Success",
                detail: "Institution prioritisation",
              });
            },
            (error) => {
              console.error("Error: ", error);
              this.updateLoading = false;
              this.messageService.add({
                key: "tst",
                severity: "error",
                summary: "Error",
                detail:
                  "Sorry, our service is currently unavailable. Our team is working to fix the issue. Please try again later.",
              });
            }
          );
      },
      reject: () => {
        //Rejected
      },
    });
  }

  deprioritizeInstitution() {
    this.confirmationService.confirm({
      key: "confirm1",
      message: "Are you sure you want deprioritise this institution?",
      accept: () => {
        const request = {
          uuid: this.updateInstDetails.uuid,
          userId: this.sessionService.getLoginObject().id,
        };

        this.tertiaryVerifyService
          .tertiaryGenericPost(
            request,
            this.sessionService.getLoginObject().token,
            "deprioritise_institution"
          )
          .subscribe(
            (response) => {
              this.messageService.add({
                key: "tst",
                severity: "info",
                summary: "Success",
                detail: "Institution prioritisation",
              });
            },
            (error) => {
              console.error("Error: ", error);
              this.updateLoading = false;
              this.messageService.add({
                key: "tst",
                severity: "error",
                summary: "Error",
                detail:
                  "Sorry, our service is currently unavailable. Our team is working to fix the issue. Please try again later.",
              });
            }
          );
      },
      reject: () => {
        //Rejected
      },
    });
  }

  updateExpiredInst() {
    this.confirmationService.confirm({
      key: "confirm1",
      message:
        "This action will set the status to Expired, Are you sure you want update the status?",
      accept: () => {
        const request = {
          institutionId: this.updateInstDetails.id,
          status: "Expired",
        };

        console.info("Request: " + JSON.stringify(request));

        this.tertiaryVerifyService
          .tertiaryGenericPost(
            request,
            this.sessionService.getLoginObject().token,
            "update_institution_status"
          )
          .subscribe(
            (response) => {
              this.messageService.add({
                key: "tst",
                severity: "info",
                summary: "Success",
                detail: "Institution status updated",
              });
              this.showUpdateStartDatePopup = false;
              this.refreshInstitution();
            },
            (error) => {
              console.error("Error: ", error);
              this.updateLoading = false;
              this.messageService.add({
                key: "tst",
                severity: "error",
                summary: "Error",
                detail:
                  "Sorry, our service is currently unavailable. Our team is working to fix the issue. Please try again later.",
              });
            }
          );
      },
      reject: () => {
        //Rejected
      },
    });
  }

  discardData(event: Event) {
    console.info("Discard Data...");
    this.confirmationService.confirm({
      key: "confirm2",
      target: event.currentTarget as EventTarget,
      message: "Are you sure that you want discard the changes?",
      icon: "pi pi-exclamation-triangle",
      accept: () => {
        this.resetInstitutionForm();
        this.messageService.add({
          key: "tst",
          severity: "warn",
          summary: "Discard",
          detail: "The changes has been discarded.",
        });
      },
      reject: () => {
        this.messageService.add({
          key: "tst",
          severity: "info",
          summary: "Rejected",
          detail: "Thank you, save your changes when you are done!",
        });
      },
    });
  }

  findSelectedOption(options: DropDown[]) {
    var selected;
    if (options != null && options.length > 0) {
      options.forEach((item) => {
        if (item.selected) {
          selected = item;
          return true;
        }
        return false;
      });
    }
    return selected;
  }

  get formValid() {
    return [this.institutionTypeControl, this.accreditationNumberControl, this.institutionNameControl,
      this.contactNumberControl, this.alternativeContactNumberControl, this.emailControl,
      this.applyLinkControl].every(control => control.valid);
  }

  updateData() {
    if (this.updateLoading || !this.formValid) return;
    const start = this.updateInstDetails.accreditationStartDate as Date | null;
    const end = this.updateInstDetails.accreditationEndDate as Date | null;
    if (!!start !== !!end || (start && end && end < start)) {
      this.messageService.add({key: "tst", severity: "warn", summary: "Error",
        detail: "Select both accreditation dates and make sure the end date follows the start date."});
      return;
    }
    this.updateLoading = true;
    const request = {
      id: this.updateInstDetails.id,
      creatorUserID: this.sessionService.getLoginObject().id,
      institutionName: this.institutionNameControl.value,
      contactNumber: this.contactNumberControl.value,
      email: this.emailControl.value,
      alternativeContactNumber: this.alternativeContactNumberControl.value,
      accreditationNumber: this.accreditationNumberControl.value,
      institutionType: this.institutionTypeControl.value.option,
      applyLink: this.applyLinkControl.value,
      accreditationStartDate: this.updateInstDetails.accreditationStartDate,
      accreditationEndDate: this.updateInstDetails.accreditationEndDate,
    };

    this.tertiaryVerifyService
      .tertiaryGenericPost(
        request,
        this.sessionService.getLoginObject().token,
        "update_institution"
      )
      .subscribe(
        (response) => {
          this.messageService.add({
            key: "tst",
            severity: "info",
            summary: "Success",
            detail: "Institution successfully updated",
          });
          this.refreshInstitution(() => {
            this.updateLoading = false;
            this.nextPage();
          });
        },
        (error) => {
          console.error("Error: ", error);
          this.updateLoading = false;

          if (error.status == 400) {
            this.messageService.add({
              key: "tst",
              severity: "warn",
              summary: "Error",
              detail: error.error.message,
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

  nextPage() {
    this.router.navigate(["/pages/manage-institution/address-details"],
      { queryParams: { uuid: this.manageInstDetails.uuid } });
  }

  async onFileSelected(event: Event) {
    const input = event.target as HTMLInputElement;
    const file = input.files?.[0];
    input.value = "";
    if (!file || this.uploadingImage) return;
    if (!["image/jpeg", "image/png", "image/gif"].includes(file.type) || file.size > 5 * 1024 * 1024) {
      this.messageService.add({key: "tst", severity: "warn", summary: "Invalid image",
        detail: "Choose a JPG, PNG or GIF image under 5 MB."});
      return;
    }
    const institutionId = this.manageInstDetails.id;
    this.uploadingImage = true;
    let prepared;
    try {
      prepared = await prepareImageUpload(file);
    } catch {
      this.uploadingImage = false;
      this.messageService.add({key: "tst", severity: "error", summary: "Image upload failed",
        detail: "The image could not be read or compressed. Please choose another image."});
      return;
    }
    if (this.manageInstDetails?.id !== institutionId) { this.uploadingImage = false; return; }
    this.tertiaryVerifyService.tertiaryGenericPost(
      {institutionId, image: prepared.image, contentType: prepared.contentType},
      this.sessionService.getLoginObject().token, "update_institution_image"
    ).subscribe({
      next: () => {
        this.uploadingImage = false;
        this.refreshInstitution();
        this.messageService.add({key: "tst", severity: "success", summary: "Success", detail: "Image uploaded successfully"});
      },
      error: error => {
        this.uploadingImage = false;
        this.messageService.add({key: "tst", severity: "error", summary: "Image upload failed",
          detail: imageUploadErrorMessage(error, "The image could not be uploaded.")});
      }
    });
  }

  refreshInstitution(callback?: () => void) {
    this.tertiaryVerifyService.tertiaryGenericGet(
      this.sessionService.getLoginObject().token,
      "find_institution_by_uuid/" + this.manageInstDetails.uuid).subscribe({
      next: response => {
        this.tertiaryVerifyService.setManageInstDetails(response);
        callback?.();
      },
      error: () => {
        this.updateLoading = false;
        this.messageService.add({key: "tst", severity: "error", summary: "Error",
          detail: "The institution could not be refreshed. Please reload the page."});
      }
    });
  }
}
