import { latestNotificationProvider } from 'src/app/service/latest-notification.service';
import { Component, DestroyRef, ElementRef, OnInit, ViewChild } from "@angular/core";
import { FormControl, Validators } from "@angular/forms";
import { Router } from "@angular/router";
import { takeUntilDestroyed } from "@angular/core/rxjs-interop";
import { Table } from "primeng/table";
import { ConfirmationService, MessageService } from "primeng/api";
import { DropDown } from "src/app/model/DropDown";
import { MessageResponse } from "src/app/model/MessageResponse";
import { UserDetails } from "src/app/model/UserDetails";
import { SessionService } from "src/app/service/session.service";
import { TertiaryVerifyService } from "src/app/service/tertiary-verify.service";

@Component({
    standalone: false,
  selector: "app-address-details",
  templateUrl: "./address-details.component.html",
  providers: [latestNotificationProvider, ConfirmationService],
})
export class AddressDetailsComponent implements OnInit {
  userDetails: UserDetails;
  residentialAddress: any;
  sameAsResAddress: any;
  sameAsResAddressOptions: any;
  residentialAddressLoading = false;
  institutionDetails: any;
  loading: boolean = true;
  addressList: any;
  updateLoading: boolean;
  cityList: any;
  provinceList: any;
  token: string;
  @ViewChild("filter") filter?: ElementRef<HTMLInputElement>;

  /**
   * Residential Address Controllers/validators
   * */
  ressAddressLine1Control = new FormControl("", [Validators.required]);
  ressAddressLine2Control = new FormControl("", [Validators.required]);
  ressAddressLine3Control = new FormControl("", [Validators.required]);
  ressAddressexamCenterNumControl = new FormControl("", [Validators.required]);
  ressAddressPostalCodeControl = new FormControl("", [
    Validators.required,
    Validators.pattern("\\d{4}"),
  ]);
  ressAddressCityControl = new FormControl("", [Validators.required]);
  ressAddressProvinceControl = new FormControl("", [Validators.required]);

  serviceUnavailableMssg =
    "Sorry, our service is currently unavailable. Our team is working to fix the issue. Please try again later.";

  constructor(
    private sessionService: SessionService,
    private tertiaryVerifyService: TertiaryVerifyService,
    private messageService: MessageService,
    private confirmationService: ConfirmationService,
    private router: Router,
    private destroyRef: DestroyRef
  ) {}

  ngOnInit() {

    this.token = this.sessionService.getLoginObject().token;
    
    this.loadCities();
    this.loadProvince();
    this.ressAddressProvinceControl.valueChanges.pipe(takeUntilDestroyed(this.destroyRef)).subscribe(() => {
      if (this.ressAddressCityControl.value && !this.filteredCities.some(city => city.description === this.ressAddressCityControl.value)) {
        this.ressAddressCityControl.reset("");
      }
    });

    this.userDetails = this.sessionService.getUserDetailsObject();
    //this.sameAsResAddress = "NO";
    this.sameAsResAddressOptions = [
      { name: "NO", value: 1 },
      { name: "YES", value: 2 },
    ];
    this.sameAsResAddress = { name: "", value: 0 };

    this.tertiaryVerifyService.manageInstDetails$.pipe(takeUntilDestroyed(this.destroyRef)).subscribe((data) => {
      if (!data?.id) { this.institutionDetails = null; return; }
      this.institutionDetails = data;
      this.clearAddressDetails();
      this.buildAddressList(this.institutionDetails.addressList);

      this.loading = false;
    });
  }

  loadCities() {
    this.tertiaryVerifyService
      .lookupGenericGet(this.token, "find_all_cities")
      .subscribe(
        (response) => {
          this.cityList = response;
          this.loading = false;
        },
        (error) => {
          console.error("Error:", error);
          if (error.status === 402) {
            this.router.navigate(["/access"]);
          } else {
            this.router.navigate(["/error"]);
          }
        }
      );
  }

  loadProvince() {
    this.tertiaryVerifyService
      .lookupGenericGet(this.token, "find_all_provinces")
      .subscribe(
        (response) => {
          this.provinceList = response;
          this.loading = false;
        },
        (error) => {
          console.error("Error:", error);
          if (error.status === 402) {
            this.router.navigate(["/access"]);
          } else {
            this.router.navigate(["/error"]);
          }
        }
      );
  }

  get filteredCities() {
    const province = this.ressAddressProvinceControl.value;
    return (this.cityList || []).filter(city => province && city.province?.description === province);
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

  updateResidentialAddress() {
    this.residentialAddressLoading = true;

    this.tertiaryVerifyService
      .updateAddresDetails(
        this.residentialAddress,
        this.sessionService.getLoginObject().token
      )
      .subscribe(
        (response) => {
          this.residentialAddressLoading = false;
          this.showSuccessViaToast(
            "Institution residential address details have been successfully updated."
          );
        },
        (error) => {
          console.error("Error: ", error);
          this.residentialAddressLoading = false;
          this.showErrorViaToast(this.serviceUnavailableMssg);
        }
      );
  }

  discardData(event: Event, addressType: string) {
    console.info("Discard Data...");
    this.confirmationService.confirm({
      key: "confirm2",
      target: event.currentTarget as EventTarget,
      message: "Are you sure that you want discard the changes?",
      icon: "pi pi-exclamation-triangle",
      accept: () => {
        this.clearAddressDetails();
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

  showErrorViaToast(mssg: string) {
    this.messageService.add({
      key: "tst",
      severity: "error",
      summary: "Error Message",
      detail: mssg,
    });
  }

  showSuccessViaToast(mssg: string) {
    this.messageService.add({
      key: "tst",
      severity: "success",
      summary: "Success Message",
      detail: mssg,
    });
  }

  saveAddress() {
    if (!this.institutionDetails || this.updateLoading || this.ressAddressLine1Control.invalid
        || this.ressAddressLine2Control.invalid || this.ressAddressPostalCodeControl.invalid
        || this.ressAddressCityControl.invalid || this.ressAddressProvinceControl.invalid) return;
    const request = {
      ...this.residentialAddress,
      addressLine1: this.ressAddressLine1Control.value,
      addressLine2: this.ressAddressLine2Control.value,
      code: this.ressAddressPostalCodeControl.value,
      city: this.ressAddressCityControl.value,
      province: this.ressAddressProvinceControl.value,
    };
    this.updateLoading = true;
    this.tertiaryVerifyService.tertiaryGenericPost(
      request, this.token, "save_institution_address"
    ).subscribe({
      next: () => {
        this.refreshInstitution();
        this.showSuccessViaToast("Address successfully updated");
      },
      error: (error) => {
        this.updateLoading = false;
        this.showErrorViaToast(error?.error?.message || this.serviceUnavailableMssg);
      }
    });
  }

  refreshInstitution() {
    this.tertiaryVerifyService.tertiaryGenericGet(this.token,
      "find_institution_by_uuid/" + this.institutionDetails.uuid).subscribe({
      next: response => {
        this.updateLoading = false;
        this.tertiaryVerifyService.setManageInstDetails(response);
      },
      error: () => {
        this.updateLoading = false;
        this.showErrorViaToast("Address saved or deleted, but the institution could not be refreshed. Reload the page.");
      }
    });
  }

  nextPage() {
    this.router.navigate(["/pages/manage-institution/courses-details"],
      { queryParams: { uuid: this.institutionDetails.uuid } });
  }

  updateAddressData(data: any) {
    this.residentialAddress = { ...data };
    this.ressAddressLine1Control.reset(data.addressLine1);
    this.ressAddressLine2Control.reset(data.addressLine2);
    this.ressAddressPostalCodeControl.reset(data.code);
    this.ressAddressProvinceControl.reset(data.province);
    this.ressAddressCityControl.reset(data.city);
    window.scrollTo({top: 0, behavior: "smooth"});
  }

  clear(table: Table) {
    table.clear();
    if (this.filter) this.filter.nativeElement.value = "";
  }

  deleteAddress(event: Event, data: any) {
    if (this.updateLoading) return;
    this.confirmationService.confirm({
      key: "confirm2",
      message:
        "Only address that are not linked to a course can be deleted. Are you sure that you want delete this address?",
      icon: "pi pi-exclamation-triangle",
      accept: () => {
        this.updateLoading = true;
        this.tertiaryVerifyService
          .tertiaryGenericDelete(
            this.sessionService.getLoginObject().token,
            "delete_address/" + data.id
          )
          .subscribe(
            (response) => {

              console.info("response: ", JSON.stringify(response ));

              this.messageService.add({
                key: "tst",
                severity: "info",
                summary: "Success",
                detail: "Address successfully deleted",
              });
              this.refreshInstitution();
            },
            (error) => {
              this.updateLoading = false;
              console.error("Error: ", error);
              if (error.status == 422) {
                this.messageService.add({
                  key: "tst",
                  severity: "warn",
                  summary: "Error",
                  detail: "Address is in use and cannot be deleted.",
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
      },
      reject: () => {
        //Address not deleted
      },
    });
  }

  clearAddressDetails() {
    this.residentialAddress = {
      institutionId: this.institutionDetails.id,
      addressLine1: "",
      addressLine2: "",
      addressLine3: "",
      addressLine4: "",
      code: "",
      examinationNumber: "",
      city: null,
      province: null,
    };

    this.ressAddressLine1Control.reset("");
    this.ressAddressLine2Control.reset("");
    this.ressAddressLine3Control.reset("");
    this.ressAddressexamCenterNumControl.reset("");
    this.ressAddressPostalCodeControl.reset("");
    this.ressAddressCityControl.reset("");
    this.ressAddressProvinceControl.reset("");
  
  }

  buildAddressList(list: any) {
    this.addressList = [];
    (list || []).forEach((addr) => {
      const address = {
        id: addr.id,
        institutionId: this.institutionDetails.id,
        addressLine1: addr.addressLine1,
        addressLine2: addr.addressLine2,
        addressLine3: addr.addressLine3,
        addressLine4: addr.addressLine4,
        code: addr.code,
        examinationNumber: addr.examinationNumber,
        city: this.findSelectedOption(addr.cityList)?.option ?? addr.city,
        province: this.findSelectedOption(addr.provinceList)?.option ?? addr.province,
      };

      this.addressList.push(address);
    });
  }

  removeAddressFromList(data: any) {
    const addressIndex = this.addressList.findIndex(
      (address) => address.id === data.id
    );
    if (addressIndex !== -1) {
      this.addressList.splice(addressIndex, 1);
    }
  }
}
