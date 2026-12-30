import { Injectable } from "@angular/core";
import { HttpHeaders, HttpClient } from "@angular/common/http";
import { Observable, BehaviorSubject, switchMap, timer, catchError, map, of, EMPTY } from "rxjs";
import { SessionService } from "./session.service";
import { DatePipe } from "@angular/common";
import { environment } from "../../environments/environment";

@Injectable({
  providedIn: "root",
})

export class TertiaryVerifyService {
  private baseUrl = environment.apiBaseUrl;
  private tasksPollInterval = 5000; //5 Seconds
  private dashboardPollInterval = 30000; //30 Seconds
  private authHostName = this.baseUrl + "/api/tertiary_verify/auth/";
  private userHostName = this.baseUrl + "/api/tertiary_verify/user/";
  private lookupHostName = this.baseUrl + "/api/tertiary_verify/lookups/";
  private tertiaryHostName = this.baseUrl + "/api/tertiary_verify/";

  private manageInstDetailsDataSubject: BehaviorSubject<string[]> =
    new BehaviorSubject<string[]>([]);
  public manageInstDetails$: Observable<any> =
    this.manageInstDetailsDataSubject.asObservable();

  constructor(private http: HttpClient,private datePipe: DatePipe,private sessionService: SessionService) {}

  setManageInstDetails(data: any): void {
    this.manageInstDetailsDataSubject.next(data);
  }

  login(username: string, password: string) {
    const requestBody = {
      username: username,
      password: password,
    };
    return this.http.post(this.authHostName + "login", requestBody);
  }

  resetPassword(email: string, idNumber: string) {
    const requestBody = {
      email: email,
      idNumber: idNumber,
    };
    return this.http.post(this.authHostName + "forgot_password", requestBody);
  }

  changePassword(
    newPassword: string,
    confirmPassword: string,
    userId: number,
    token: string
  ) {
    const requestBody = {
      userId: userId,
      newPassword: newPassword,
      confirmPassword: confirmPassword,
    };

    const headers = new HttpHeaders({
      "Content-Type": "application/json",
      Authorization: "Bearer " + token,
    });

    return this.http.post(this.userHostName + "change_password", requestBody, {
      headers,
    });
  }

  registerUser(requestBody: any, token: string) {
    const headers = new HttpHeaders({
      "Content-Type": "application/json",
      Authorization: "Bearer " + token,
    });

    return this.http.post(
      this.userHostName + "register_user",
      requestBody,
      {
        headers,
      }
    );
  }

   updateUserRoles(requestBody: any, token: string) {
    const headers = new HttpHeaders({
      "Content-Type": "application/json",
      Authorization: "Bearer " + token,
    });

    return this.http.post(
      this.userHostName + "update_user_roles",
      requestBody,
      {
        headers,
      }
    );
  }

  updateUserDetails(requestBody: any, token: string) {
    const headers = new HttpHeaders({
      "Content-Type": "application/json",
      Authorization: "Bearer " + token,
    });

    return this.http.post(
      this.userHostName + "update_user_details",
      requestBody,
      {
        headers,
      }
    );
  }

  updateAddresDetails(requestBody: any, token: string) {
    const headers = new HttpHeaders({
      "Content-Type": "application/json",
      Authorization: "Bearer " + token,
    });

    return this.http.post(
      this.userHostName + "update_address_details",
      requestBody,
      {
        headers,
      }
    );
  }

  updatePassword(requestBody: any, token: string) {
    const headers = new HttpHeaders({
      "Content-Type": "application/json",
      Authorization: "Bearer " + token,
    });

    return this.http.post(this.userHostName + "update_password", requestBody, {
      headers,
    });
  }

  updateProfileImage(image: string, contentType: string, token: string) {
    const headers = new HttpHeaders({
      "Content-Type": "application/json",
      Authorization: "Bearer " + token,
    });

    return this.http.post(
      this.userHostName + "update_profile_image",
      { image, contentType },
      { headers },
    );
  }

  refreshTokenExpiryTime(email: string, token: string) {
    const headers = new HttpHeaders({
      "Content-Type": "application/json",
      Authorization: "Bearer " + token,
    });
    return this.http.get(
      this.authHostName + "refresh_token_expiry_time/" + encodeURIComponent(email),
      { headers }
    );
  }

  findUserDetailsById(id: number, token: string) {
    const headers = new HttpHeaders({
      "Content-Type": "application/json",
      Authorization: "Bearer " + token,
    });
    return this.http.get(this.userHostName + "find_user_details_by_id/" + id, {
      headers,
    });
  }

  /**LOOKUP SERVICES */

  lookupGenericGet(token: string, serviceName: string) {
    const headers = new HttpHeaders({
      "Content-Type": "application/json",
      Authorization: "Bearer " + token,
    });
    return this.http.get(this.lookupHostName + serviceName, {
      headers,
    });
  }

  lookupGenericPost(requestBody: any, token: string, serviceName: string) {
    const headers = new HttpHeaders({
      "Content-Type": "application/json",
      Authorization: "Bearer " + token,
    });
    return this.http.post(this.lookupHostName + serviceName, requestBody, {
      headers,
    });
  }

  lookupGenericDelete(token: string, serviceName: string) {
    const headers = new HttpHeaders({
      "Content-Type": "application/json",
      Authorization: "Bearer " + token,
    });

    return this.http.delete(this.lookupHostName + serviceName, {
      headers,
    });
  }

  tertiaryGenericGet(token: string, serviceName: string) {
    const headers = new HttpHeaders({
      "Content-Type": "application/json",
      Authorization: "Bearer " + token,
    });
    return this.http.get(this.tertiaryHostName + serviceName, {
      headers,
    });
  }

  userGenericGet(token: string, serviceName: string) {
    const headers = new HttpHeaders({
      "Content-Type": "application/json",
      Authorization: "Bearer " + token,
    });
    return this.http.get(this.userHostName + serviceName, {
      headers,
    });
  }

  userGenericDelete(token: string, serviceName: string) {
    const headers = new HttpHeaders({
      "Content-Type": "application/json",
      Authorization: "Bearer " + token,
    });

    return this.http.delete(this.userHostName + serviceName, {
      headers,
    });
  }

  tertiaryGenericPost(requestBody: any, token: string, serviceName: string) {
    const headers = new HttpHeaders({
      "Content-Type": "application/json",
      Authorization: "Bearer " + token,
    });

    return this.http.post(this.tertiaryHostName + serviceName, requestBody, {
      headers,
    });
  }

  tertiaryGenericDelete(token: string, serviceName: string) {
    const headers = new HttpHeaders({
      "Content-Type": "application/json",
      Authorization: "Bearer " + token,
    });

    return this.http.delete(this.tertiaryHostName + serviceName, {
      headers,
    });
  }

  // A failed poll no longer terminates the stream. Resolve the current JWT and dates
  // at each poll so a refreshed session, midnight or month rollover is handled correctly.
  private poll(endpoint: () => string, interval: number): Observable<{value: any, failed: boolean}> {
    return timer(0, interval).pipe(switchMap(() => {
      const session = this.sessionService.getLoginObject();
      if (!session?.token) return EMPTY;
      const headers = new HttpHeaders({
        "Content-Type": "application/json",
        Authorization: "Bearer " + session.token
      });
      return this.http.get(this.tertiaryHostName + endpoint(), { headers }).pipe(
        map(value => ({ value, failed: false })),
        catchError(() => of({ value: null, failed: true }))
      );
    }));
  }

  startPollingTasks(userId: number, token: string) {
    return this.poll(() => "find_tasks_by_user_id/" + userId, this.tasksPollInterval);
  }

  startPollingDashboardCardsReport(token: string) {
    return this.poll(() => "dashboard_cards_report", this.dashboardPollInterval);
  }

  startPollingAllMailLogs(token: string) {
    return this.poll(() => "find_all_mailLogs", this.dashboardPollInterval);
  }

  startPollingPendingMail(token: string) {
    return this.poll(() => "find_pending_email", this.dashboardPollInterval);
  }

  startPollingUserTaskChart(userId: number, token: string) {
    return this.poll(() => "find_task_chart/" + userId, this.dashboardPollInterval);
  }

  startPollingLineChartStarts(token: string) {
    return this.poll(() => "get_chart_stats_data_for_year/" + new Date().getFullYear(), this.dashboardPollInterval);
  }

  startPollingBarChartStartsForCurrentDay(token: string) {
    return this.poll(() => "get_bar_graph_stats_data_for_date/" + this.datePipe.transform(new Date(), 'dd-MM-yyyy'), this.dashboardPollInterval);
  }

  startPollingBarChartStartsForCurrentMonth(token: string) {
    return this.poll(() => "get_bar_graph_stats_data_for_month/" + (new Date().getMonth() + 1), this.dashboardPollInterval);
  }
}
