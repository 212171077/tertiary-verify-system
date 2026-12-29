import { Component, OnDestroy, OnInit } from "@angular/core";
import { PrimeNG } from "primeng/config";
import { SessionService } from "./service/session.service";
import { Router } from "@angular/router";
import { TertiaryVerifyService } from "./service/tertiary-verify.service";
import { Subscription } from "rxjs";

@Component({
    standalone: false,
  selector: "app-root",
  templateUrl: "./app.component.html",
})
export class AppComponent implements OnInit, OnDestroy {
  layoutMode = "static"; //static overlay horizontal slim

  lightMenu = true; //true or false

  topbarColor = "layout-topbar-teal";

  inlineUser = true; //true or false

  isRTL = false; //true or false (side bar)

  inputStyle = "outlined"; //outlined or filled

  ripple = true;

  showPopup = false;

  counter: number = 60;

  intervalId: ReturnType<typeof setInterval>;
  renewing = false;
  private expirySubscription: Subscription;

  constructor(
    private primengConfig: PrimeNG,
    private sessionService: SessionService,
    private router: Router,
    private tertiaryVerifyService: TertiaryVerifyService
  ) {}

  ngOnInit() {
    this.primengConfig.ripple.set(true);

    this.expirySubscription = this.sessionService.getTokenExpiredObservable().subscribe(expiring => {
      this.showPopup = expiring;
      if (expiring) this.startCounter();
      else this.stopCounter();
    });
    this.sessionService.restoreExpiryTimer();
  }

  ngOnDestroy() {
    this.stopCounter();
    this.expirySubscription?.unsubscribe();
  }

  sessionExpiredContinue() {
    const login = this.sessionService.getLoginObject();
    if (this.renewing) return;
    if (!login || login.changePassword || this.sessionService.isTokenExpired()) {
      this.sessionExpiredExit();
      return;
    }
    this.renewing = true;
    this.tertiaryVerifyService.refreshTokenExpiryTime(login.email, login.token).subscribe({
      next: (response: any) => {
        this.renewing = false;
        // A late refresh response must not resurrect a signed-out or replaced account.
        if (this.sessionService.getLoginObject()?.token !== login.token) return;
        if (!response?.token || response.id !== login.id) {
          this.sessionExpiredExit();
          return;
        }
        this.sessionService.setLoginObject(response);
        if (this.sessionService.isTokenExpired()) this.sessionExpiredExit();
      },
      error: () => {
        this.renewing = false;
        if (this.sessionService.getLoginObject()?.token === login.token) this.sessionExpiredExit();
      }
    });
  }

  sessionExpiredExit() {
    this.showPopup = false;
    this.stopCounter();
    this.sessionService.clearSessionData();
    this.router.navigate(["/login"]);
  }

  startCounter() {
    this.stopCounter();
    const update = () => {
      this.counter = Math.min(60, Math.ceil(this.sessionService.remainingSessionMs() / 1000));
      if (this.counter <= 0) this.sessionExpiredExit();
    };
    update();
    if (this.counter > 0) this.intervalId = setInterval(update, 250);
  }

  stopCounter() {
    clearInterval(this.intervalId);
    this.intervalId = undefined;
  }

  getAnimationDuration(): string {
    return this.counter + "s";
  }
}
