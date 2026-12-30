import { Component, DestroyRef } from "@angular/core";
import { ActivatedRoute, Router } from "@angular/router";
import { distinctUntilChanged, map, switchMap, EMPTY } from "rxjs";
import { takeUntilDestroyed } from "@angular/core/rxjs-interop";
import { MenuItem } from "primeng/api";
import { LoginResponse } from "src/app/model/LoginResponse";
import { SessionService } from "src/app/service/session.service";
import { TertiaryVerifyService } from "src/app/service/tertiary-verify.service";

@Component({
    standalone: false,
  selector: "app-manage-institution",
  templateUrl: "./manage-institution.component.html",
})
export class ManageInstitutionComponent {
  routeItems: MenuItem[];
  activeIndex: number = 0;
  loginResponse: LoginResponse;
  token: string;
  uuid: string;

  constructor(
    private sessionService: SessionService,
    private tertiaryVerifyService: TertiaryVerifyService,
    private router: Router,
    private activatedRoute: ActivatedRoute,
    private destroyRef: DestroyRef
  ) {}

  ngOnInit() {
    this.loginResponse = this.sessionService.getLoginObject();
    this.token = this.loginResponse.token;
    this.activatedRoute.queryParamMap.pipe(
      map(params => params.get("uuid")),
      distinctUntilChanged(),
      switchMap(uuid => {
        this.tertiaryVerifyService.setManageInstDetails(null);
        if (!uuid) {
          this.router.navigate(["/pages/institution-registration"]);
          return EMPTY;
        }
        this.uuid = uuid;
        return this.tertiaryVerifyService.tertiaryGenericGet(this.token, "find_institution_by_uuid/" + uuid);
      }),
      takeUntilDestroyed(this.destroyRef)
    ).subscribe({
      next: response => this.tertiaryVerifyService.setManageInstDetails(response),
      error: error => this.router.navigate([error.status === 402 || error.status === 403 ? "/access" : "/error"])
    });

    this.routeItems = [
      {
        label: "Institution Details",
        routerLink: "/pages/manage-institution/institution-details",
      },
      {
        label: "Address Details",
        routerLink: "/pages/manage-institution/address-details",
      },
      {
        label: "Courses Details",
        routerLink: "/pages/manage-institution/courses-details",
      },
      {
        label: "Confirm Details",
        routerLink: "/pages/manage-institution/confirm-details",
      },
    ];
  }
  chan() {
    this.activeIndex += 1;
    console.info("Active Index: "+this.activeIndex);
  }

}
