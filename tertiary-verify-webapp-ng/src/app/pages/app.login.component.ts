import { latestNotificationProvider } from 'src/app/service/latest-notification.service';
import { Component } from "@angular/core";
import { TertiaryVerifyService } from "../service/tertiary-verify.service";
import { SessionService } from "../service/session.service";
import { ActivatedRoute, Router } from "@angular/router";
import { LoginResponse } from "../model/LoginResponse";
import { ErrorResponse } from "../model/ErrorResponse";
import { CommonUtil } from "../common/CommonUtil";
import { FormControl, Validators } from "@angular/forms";
import { ConfirmationService, MessageService } from "primeng/api";

@Component({
    standalone: false,
  selector: "app-login",
  templateUrl: "./app.login.component.html",
  providers: [latestNotificationProvider, ConfirmationService],
})
export class AppLoginComponent {
  displayForm: string = "login";
  username: string;
  password: string;
  errorMssg: string;
  successMssg: string;
  email: string;
  idNumber: string;
  newPassword: string;
  confirmPassword: string;
  errorResponse: ErrorResponse;
  contactUsRequest: any;
  contactUsErrorMssg: string;
  contactUsSuccessMssg: string;
  isLoading: boolean;
  contactUsLoading = false;

  fullNameControl = new FormControl("", [
    Validators.required,
    Validators.pattern(/^(?=.*[a-zA-Z])(?!\d+$).{2,}$/),
    Validators.minLength(1),
    Validators.maxLength(100),
  ]);

  messageControl = new FormControl("", [
    Validators.required,
    Validators.minLength(1),
    Validators.maxLength(500),
  ]);

  emailControl = new FormControl("", [Validators.required, Validators.email]);

  cellNumberControl = new FormControl("", [
    Validators.required
  ]);

  constructor(
    private service: TertiaryVerifyService,
    private sessionService: SessionService,
    private router: Router,
    private activatedRoute: ActivatedRoute,
    private messageService: MessageService,
    private confirmationService: ConfirmationService
  ) {}

  ngOnInit() {
    this.isLoading = false;
    this.activatedRoute.queryParams.subscribe((params) => {
      const requested = params["dispaly-form"];
      const forced = this.sessionService.getLoginObject()?.changePassword
        && !this.sessionService.isTokenExpired();
      if (requested === "change-password") {
        this.displayForm = forced ? "change-password" : "login";
      } else if (["login", "support", "data-privacy", "forgot-password"].includes(requested)) {
        this.displayForm = requested;
      } else if (forced) {
        this.displayForm = "change-password";
      }
      this.errorMssg = null;
      this.successMssg = null;
      this.errorResponse = null;
    });

    this.contactUsRequest = {
      'cellNumber': '',
      'email': '',
      'fullName': '',
      'message': ''
    };
  }

  sendContactUsMessage(){
    if (this.contactUsLoading) return;
    this.contactUsErrorMssg = null;
    this.contactUsSuccessMssg = null;
    this.contactUsLoading = true;
    this.service
    .tertiaryGenericPost(
      this.contactUsRequest,
      null,
      "contact_us"
    )
    .subscribe(
      (response) => {
       this.contactUsLoading = false;
       this.contactUsSuccessMssg = "Your message was sent successfully. Our support team will contact you if a response is needed.";
      },
      (error) => {
        console.error("Error: ", error);
        this.contactUsLoading = false;
        this.contactUsErrorMssg = "Sorry, our service is currently unavailable. Our team is working to fix the issue. Please try again later.";
      }
    );

  }

  switchForm(value) {
    this.errorMssg = null;
    this.successMssg = null;
    this.errorResponse = null;
    if (value === "login" && this.displayForm === "change-password") this.sessionService.clearSessionData();
    this.displayForm = value;
  }

  login() {
    if (this.isLoading) return;
    this.isLoading = true;
    this.errorMssg = null;
    this.sessionService.clearSessionData();
    this.service.login(this.username, this.password).subscribe(
      (response) => {
        this.sessionService.setLoginObject(response);
        var loginResponse: LoginResponse = response as LoginResponse;
        if (loginResponse.changePassword) {
          this.displayForm = "change-password";
          this.newPassword = null;
          this.confirmPassword = null;
        } else {
          this.storeUserDetailsInSession(
            loginResponse.id,
            loginResponse.token,
            true
          );
        }
        this.isLoading = false;
      },
      (error) => {
        if (error.status == 401) {
          this.errorMssg =
            "Invalid login details. Please check your username and password and try again.";
        } else if (error.status == 0) {
          this.errorMssg =
            "Sorry, our service is currently unavailable. Our team is working to fix the issue. Please try again later.";
        } else {
          console.error("Login error:", error);
          this.errorMssg =
            "The service is currently unavailable. Please try again later.";
        }
        this.isLoading = false;
      }
    );
  }

  storeUserDetailsInSession(
    id: number,
    token: string,
    navToDashboard: boolean
  ) {
    this.service.findUserDetailsById(id, token).subscribe(
      (response) => {
        this.sessionService.setUserDetailsObject(response);
        if (navToDashboard) {
          this.router.navigate(["/"]);
        }
      },
      (error) => {
        this.sessionService.clearSessionData();
        this.router.navigate(["/error"]);
      }
    );
  }

  resetPassword() {
    if (this.isLoading) return;
    this.errorMssg = null;
    this.successMssg = null;
    this.errorResponse = null;
    const email = (this.email || "").trim();
    const idNumber = String(this.idNumber || "").trim();
    if (Validators.email(new FormControl(email)) || !email || !/^\d{13}$/.test(idNumber)) {
      this.errorMssg = "Enter a valid email address and 13-digit ID number.";
      return;
    }
    this.isLoading = true;
    this.service.resetPassword(email, idNumber).subscribe({
      next: (response: any) => {
        this.isLoading = false;
        const result = response?.body ?? response;
        if (result?.success === true) {
          this.successMssg = "Your password has been successfully reset. An email has been sent to your registered email address. Please check your inbox.";
        } else {
          this.errorMssg = result?.message || "Sorry, our service is currently unavailable. Please try again later.";
        }
      },
      error: (error) => {
        this.isLoading = false;
        this.errorMssg = error.status === 400
          ? error.error?.message || "Check your email address and ID number."
          : "Sorry, our service is currently unavailable. Please try again later.";
      }
    });
  }

  changePassword() {
    if (this.isLoading) return;
    this.errorMssg = null;
    this.errorResponse = null;
    const login = this.sessionService.getLoginObject();
    if (!login?.changePassword || this.sessionService.isTokenExpired()) {
      this.sessionService.clearSessionData();
      this.switchForm("login");
      return;
    }
    if (this.newPassword !== this.confirmPassword) {
      this.errorMssg = "The passwords do not match.";
      return;
    }
    const passwordPattern = /^(?=.*[0-9])(?=.*[a-z])(?=.*[A-Z])(?=.*[@#$%^&+=])(?=\S+$).{8,}$/;
    if (!passwordPattern.test(this.newPassword || "")) {
      this.errorMssg = "Use at least 8 characters, including an uppercase letter, a lowercase letter, a number and a special character.";
      return;
    }
    this.isLoading = true;
    this.service.changePassword(this.newPassword, this.confirmPassword, login.id, login.token).subscribe({
      next: () => {
        this.isLoading = false;
        this.newPassword = null;
        this.confirmPassword = null;
        this.password = null;
        this.sessionService.setLoginObject({ ...login, changePassword: false });
        this.storeUserDetailsInSession(login.id, login.token, true);
      },
      error: (error) => {
        this.isLoading = false;
        if (error.status === 400) {
          this.errorResponse = CommonUtil.buildErrorResponse(error);
          if (!this.errorResponse) this.errorMssg = error.error?.message || "Please check the password.";
        } else if (error.status === 401 || error.status === 403) {
          this.sessionService.clearSessionData();
          this.switchForm("login");
          this.errorMssg = "Your session has ended. Please sign in again.";
        } else {
          this.errorMssg = "Sorry, our service is currently unavailable. Please try again later.";
        }
      }
    });
  }
}
