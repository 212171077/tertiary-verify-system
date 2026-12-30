import { latestNotificationProvider } from 'src/app/service/latest-notification.service';
import {
  ChangeDetectorRef,
  Component,
  ElementRef,
  Renderer2,
  ViewChild,
} from "@angular/core";
import { FormControl, Validators } from "@angular/forms";
import { Router } from "@angular/router";
import { ConfirmationService, MessageService } from "primeng/api";
import { Table } from "primeng/table";
import { DropDown } from "src/app/model/DropDown";
import { LoginResponse } from "src/app/model/LoginResponse";
import { SessionService } from "src/app/service/session.service";
import { TertiaryVerifyService } from "src/app/service/tertiary-verify.service";

@Component({
    standalone: false,
  selector: "app-users",
  templateUrl: "./users.component.html",
  providers: [latestNotificationProvider, ConfirmationService],
})
export class UsersComponent {
  loading: boolean = true;
  userDetailsLoading: boolean = false;
  userRolesLoading: boolean = false;
  loginResponse: LoginResponse;
  token: string;
  editingUserId: number | null = null;
  originalIdNumber: string | null = null;
  currentUserDetails: any;
  titleList: any;
  genderList: any;
  dataList: any[] = [];
  roleOptions: Array<{id: number; name: string; label: string}> | null = null;
  selectedRoleIds: number[] = [];
  selectedUserId: number;
  display: boolean;
  @ViewChild("filter") filter: ElementRef;
  @ViewChild("dt") table: Table;

  titleControl = new FormControl<DropDown | null>(null, [Validators.required]);
  genderControl = new FormControl<DropDown | null>(null, [Validators.required]);
  nameControl = new FormControl("", [
    Validators.required,
    Validators.pattern(/^(?=.*[a-zA-Z])(?!\d+$).{2,}$/),
    Validators.minLength(2),
    Validators.maxLength(50),
  ]);

  surnameControl = new FormControl("", [
    Validators.required,
    Validators.pattern(/^(?=.*[a-zA-Z])(?!\d+$).{2,}$/),
    Validators.minLength(2),
    Validators.maxLength(50),
  ]);

  idNumberControl = new FormControl("", [
    Validators.required,
    Validators.pattern(/^[0-9]{13}$/), // 13 digits only
    this.southAfricanIdValidator(), // Custom ID validator
  ]);

  emailControl = new FormControl("", [Validators.required, Validators.email]);

  cellNumberControl = new FormControl("", [
    Validators.required, Validators.pattern(/^(\+27|0)[6-8]\d{8}$/)
  ]);

  constructor(
    private sessionService: SessionService,
    private tertiaryVerifyService: TertiaryVerifyService,
    private messageService: MessageService,
    private router: Router,
    private confirmationService: ConfirmationService,
    private renderer: Renderer2,
    private elementRef: ElementRef,
    private cdr: ChangeDetectorRef
  ) { }

  ngOnInit() {
    this.currentUserDetails = this.sessionService.getUserDetailsObject();
    this.loginResponse = this.sessionService.getLoginObject();
    this.token = this.loginResponse.token;
    this.titleList = this.currentUserDetails.titles;
    this.genderList = this.currentUserDetails.genders;
    this.loadAllUsers();
    this.clearUserData();
    this.loadAllRoles();
  }

  updateData(data: any) {
    this.editingUserId = data.id;
    this.originalIdNumber = data.rsaId;
    this.nameControl.reset(data.name);
    this.surnameControl.reset(data.surname);
    this.emailControl.reset(data.email);
    this.cellNumberControl.reset(data.cellNumber);
    this.idNumberControl.reset(data.rsaId);
    this.titleControl.reset(this.findSelectedOption(data.titles));
    this.genderControl.reset(this.findSelectedOption(data.genders));
    this.scrollToComponent();
  }

  showRolesDialog(data: any) {
    if (!this.roleOptions || this.userRolesLoading) return;
    this.selectedRoleIds = [...new Set<number>((data.roles ?? []).map(role => Number(role.id)))];
    this.selectedUserId = data.id;
    this.display = true;
  }

  clearUserData() {
    this.editingUserId = null;
    this.originalIdNumber = null;
    this.titleControl.reset(null);
    this.genderControl.reset(null);
    this.nameControl.reset("");
    this.surnameControl.reset("");
    this.idNumberControl.reset("");
    this.emailControl.reset("");
    this.cellNumberControl.reset("");
  }

  get duplicateEmail(): boolean {
    const email = this.emailControl.value?.trim().toLowerCase();
    return !!email && this.dataList.some(user =>
      user.id !== this.editingUserId && user.email?.trim().toLowerCase() === email);
  }

  get duplicateId(): boolean {
    const id = this.idNumberControl.value?.trim();
    return !!id && this.dataList.some(user =>
      user.id !== this.editingUserId && user.rsaId === id);
  }

  get canSaveUser(): boolean {
    return !this.loading && !this.userDetailsLoading &&
      [this.titleControl, this.genderControl, this.nameControl, this.surnameControl,
       this.idNumberControl, this.emailControl, this.cellNumberControl].every(control => control.valid) &&
      !this.duplicateEmail && !this.duplicateId;
  }

  get canSaveRoles(): boolean {
    return !this.userRolesLoading && !!this.roleOptions &&
      this.selectedRoleIds.every(id => this.roleOptions.some(role => role.id === id)) &&
      this.hasGeneralUserRole;
  }

  get hasGeneralUserRole(): boolean {
    return !!this.roleOptions?.some(role => role.name === 'USER' && this.selectedRoleIds.includes(role.id));
  }

  findSelectedOption(options: DropDown[] | null | undefined) {
    if (!options || options.length === 0) {
      return null;
    }

    let selected = null;
    options.forEach((item) => {
      if (item && item.selected) {
        selected = item;
      }
    });
    return selected;
  }


  saveUserData() {
    if (!this.canSaveUser) return;
    const editing = this.editingUserId !== null;
    const request = {
      id: this.editingUserId,
      name: this.nameControl.value.trim(),
      surname: this.surnameControl.value.trim(),
      email: this.emailControl.value.trim(),
      cellNumber: this.cellNumberControl.value,
      idNumber: this.idNumberControl.value,
      title: this.titleControl.value,
      gender: this.genderControl.value,
    };
    this.userDetailsLoading = true;
    this.tertiaryVerifyService
      .registerUser(request, this.token)
      .subscribe(
        () => {
          this.userDetailsLoading = false;
          this.messageService.add({
            key: "tst",
            severity: "info",
            summary: "Success",
            detail: editing
              ? "Profile updated successfully! The user’s details have been saved."
              : "Registration successful! The user will receive an email containing their login details.",
          });
          this.clearUserData();
          this.loadAllUsers();
        },
        (error) => {
          this.userDetailsLoading = false;
          this.messageService.add({
            key: "tst", severity: "error", summary: "Error",
            detail: error.status === 400 && error.error?.message
              ? error.error.message : "Sorry, our service is currently unavailable. Please try again later.",
          });
        }
      );
  }

  updateRoles() {
    if (!this.canSaveRoles) return;
    this.userRolesLoading = true;
    let request = {
      userId: this.selectedUserId,
      roleIds: [...this.selectedRoleIds]
    };

    console.info("Update Roles Request: ", JSON.stringify(request));

    this.tertiaryVerifyService
      .updateUserRoles(
        request,
        this.sessionService.getLoginObject().token
      )
      .subscribe(
        (response) => {
          this.userRolesLoading = false;

          let msg = "User roles updated successfully!";

          this.messageService.add({
            key: "tst",
            severity: "info",
            summary: "Success",
            detail: msg,
          });
          this.loadAllUsers();
          this.loadAllRoles();
          this.display = false;
        },
        (error) => {
          console.error("Error: ", error);
          this.userRolesLoading = false;
          this.messageService.add({
            key: "tst", severity: "error", summary: "Error",
            detail: error.status === 400 && error.error?.message
              ? error.error.message : "Sorry, our service is currently unavailable. Please try again later.",
          });
        }
      );
  }

  deleteUser(event: Event, data: any) {
    this.confirmationService.confirm({
      key: "confirm2",
      target: event.currentTarget as EventTarget,
      message: "Are you sure that you want delete this user?",
      icon: "pi pi-exclamation-triangle",
      accept: () => {
        this.tertiaryVerifyService
          .userGenericDelete(
            this.sessionService.getLoginObject().token,
            "delete_user_by_id/" + data.id
          )
          .subscribe(
            (response) => {
              this.messageService.add({
                key: "tst",
                severity: "warn",
                summary: "Deleted",
                detail: "The user has been deleted.",
              });
              if (this.editingUserId === data.id) this.clearUserData();
              this.loadAllUsers();
            },
            (error) => {
              console.error("Error: ", error);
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

  loadAllUsers() {
    this.loading = true;
    this.tertiaryVerifyService
      .userGenericGet(this.token, "find_all_user_details")
      .subscribe(
        (response) => {
          this.dataList = response as any[];
          this.loading = false;
        },
        (error) => {
          console.error("Fetch user details error:", error);
          if (error.status === 402 || error.status === 403) {
            this.router.navigate(["/access"]);
          } else {
            this.router.navigate(["/error"]);
          }
        }
      );
  }

  loadAllRoles() {
    this.tertiaryVerifyService
      .userGenericGet(this.token, "find_all_roles")
      .subscribe(
        (response) => {
          const labels = {USER: 'General user', INV: 'Investigator', SPVS: 'Supervisor', ADMIN: 'Administrator'};
          this.roleOptions = (response as any[]).map(role => {
            const name = String(role.name).replace(/^ROLE_/, '');
            return {id: Number(role.id), name, label: labels[name] || name};
          });
          this.cdr.markForCheck();
        },
        (error) => {
          console.error("Fetch user details error:", error);
          if (error.status === 402 || error.status === 403) {
            this.router.navigate(["/access"]);
          } else {
            this.router.navigate(["/error"]);
          }
        }
      );
  }

  clear(table: Table) {
    table.clear();
    this.filter.nativeElement.value = "";
  }

  scrollToComponent() {
    const element = this.elementRef.nativeElement.querySelector("#mainForm");
    if (element) {
      element.scrollIntoView({ behavior: "smooth" });
    }
  }

  southAfricanIdValidator() {
    return (control: FormControl) => {
      const idNumber = control.value;

      if (!idNumber) {
        return null; // If no value, don't validate
      }

      if (this.editingUserId !== null && idNumber === this.originalIdNumber) return null;
      if (!/^[0-9]{13}$/.test(idNumber)) return { southAfricanId: true };
      // Extracting components from the ID number
      const dobPart = idNumber.substring(0, 6);
      const genderPart = idNumber.substring(6, 10);
      const citizenPart = idNumber.charAt(10);
      const checksum = idNumber.charAt(12);

      // Check the date of birth part (YYMMDD)
      const dobYear = parseInt(dobPart.substring(0, 2), 10);
      const dobMonth = parseInt(dobPart.substring(2, 4), 10);
      const dobDay = parseInt(dobPart.substring(4, 6), 10);

      if (
        dobYear < 0 ||
        dobYear > 99 ||
        dobMonth < 1 ||
        dobMonth > 12 ||
        dobDay < 1 ||
        dobDay > 31
      ) {
        return { southAfricanId: true }; // Invalid date of birth
      }

      const century = dobYear <= new Date().getFullYear() % 100 ? 2000 : 1900;
      const dob = new Date(century + dobYear, dobMonth - 1, dobDay);
      if (dob.getMonth() !== dobMonth - 1 || dob.getDate() !== dobDay || dob > new Date()) {
        return { southAfricanId: true };
      }

      // Check the gender part
      const gender = parseInt(genderPart, 10);
      if (gender < 0 || gender > 9999) {
        return { southAfricanId: true }; // Invalid gender
      }

      // Check the citizenship part
      const citizen = parseInt(citizenPart, 10);
      if (![0, 1, 2].includes(citizen)) {
        return { southAfricanId: true }; // Invalid citizenship status
      }

      // Check the Luhn algorithm for checksum
      if (!this.isLuhnValid(idNumber)) {
        return { southAfricanId: true }; // Invalid checksum
      }

      return null; // ID number is valid
    };
  }

  isLuhnValid(value: string): boolean {
    let sum = 0;
    let alternate = false;

    for (let i = value.length - 1; i >= 0; i--) {
      let digit = parseInt(value.charAt(i), 10);

      if (alternate) {
        digit *= 2;
        if (digit > 9) {
          digit -= 9;
        }
      }

      sum += digit;
      alternate = !alternate;
    }

    return sum % 10 === 0;
  }
}
