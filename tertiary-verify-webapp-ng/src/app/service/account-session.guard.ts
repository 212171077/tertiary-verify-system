import { inject } from "@angular/core";
import { CanActivateFn, Router } from "@angular/router";
import { SessionService } from "./session.service";

// Guard the shell and every child before constructing business components.
export const accountSessionGuard: CanActivateFn = () => {
  const session = inject(SessionService);
  const router = inject(Router);
  if (session.isTokenExpired()) {
    session.clearSessionData();
    return router.createUrlTree(["/login"]);
  }
  if (session.getLoginObject()?.changePassword) {
    return router.createUrlTree(["/login"], { queryParams: { "dispaly-form": "change-password" } });
  }
  return true;
};

// Lookup management and user management are admin-only pages; API authorization remains authoritative.
export const adminPageGuard: CanActivateFn = () => {
  const roles = inject(SessionService).getLoginObject()?.roles || [];
  return roles.some(role => role === "ROLE_ADMIN" || role === "ADMIN")
    ? true : inject(Router).createUrlTree(["/access"]);
};
