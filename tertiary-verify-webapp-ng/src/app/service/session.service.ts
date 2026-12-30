import { Injectable } from "@angular/core";
import jwt_decode, { JwtPayload } from "jwt-decode";
import { Observable, Subject } from "rxjs";

@Injectable({ providedIn: "root" })
export class SessionService {
  private timer: ReturnType<typeof setTimeout>;
  private tokenExpiredSubject = new Subject<boolean>();
  private userDetailsSubject = new Subject<any>();

  getUserDetailsChanges(): Observable<any> {
    return this.userDetailsSubject.asObservable();
  }

  setLoginObject(loginObject: any): void {
    sessionStorage.setItem("loginObject", JSON.stringify(loginObject));
    this.startTokenExpiryTimer();
  }

  getLoginObject(): any {
    return this.readStorage("loginObject");
  }

  clearLoginObject(): void {
    this.stopTokenExpiryTimer();
    sessionStorage.removeItem("loginObject");
    this.tokenExpiredSubject.next(false);
  }

  setUserDetailsObject(userDetails: any): void {
    sessionStorage.setItem("userDetails", JSON.stringify(userDetails));
    this.userDetailsSubject.next(userDetails);
  }

  getUserDetailsObject(): any {
    return this.readStorage("userDetails");
  }

  clearUserDetailsObject(): void {
    sessionStorage.removeItem("userDetails");
  }

  private readStorage(key: string): any {
    try {
      return JSON.parse(sessionStorage.getItem(key));
    } catch {
      sessionStorage.removeItem(key);
      return null;
    }
  }

  getTokenExpiredObservable(): Observable<boolean> {
    return this.tokenExpiredSubject.asObservable();
  }

  // Restore the warning timer on page reload as well as successful login/renewal.
  restoreExpiryTimer(): void {
    this.startTokenExpiryTimer();
  }

  remainingSessionMs(): number {
    const login = this.getLoginObject();
    if (!login?.token) return 0;
    try {
      const expiration = jwt_decode<JwtPayload>(login.token).exp;
      return Number.isFinite(expiration) ? Math.max(0, expiration * 1000 - Date.now()) : 0;
    } catch {
      return 0;
    }
  }

  private startTokenExpiryTimer(): void {
    this.stopTokenExpiryTimer();
    this.tokenExpiredSubject.next(false);
    if (!this.getLoginObject()) return;
    const remaining = this.remainingSessionMs();
    if (remaining === 0) {
      this.tokenExpiredSubject.next(true);
    } else if (remaining <= 60_000) {
      this.tokenExpiredSubject.next(true);
    } else {
      this.timer = setTimeout(() => this.tokenExpiredSubject.next(true), remaining - 60_000);
    }
  }

  private stopTokenExpiryTimer(): void {
    clearTimeout(this.timer);
    this.timer = undefined;
  }

  isTokenExpired(): boolean {
    return this.remainingSessionMs() <= 0;
  }

  clearSessionData(): void {
    this.clearUserDetailsObject();
    this.clearLoginObject();
  }
}
