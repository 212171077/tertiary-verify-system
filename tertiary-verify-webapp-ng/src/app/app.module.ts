
import {NgModule} from '@angular/core';
import {providePrimeNG} from 'primeng/config';
import Aura from '@primeuix/themes/aura';
import {definePreset} from '@primeuix/themes';

const TertiaryPreset = definePreset(Aura, {semantic: {primary: {50:'{green.50}',100:'{green.100}',200:'{green.200}',300:'{green.300}',400:'{green.400}',500:'{green.500}',600:'{green.600}',700:'{green.700}',800:'{green.800}',900:'{green.900}',950:'{green.950}'}}});
import {FormsModule} from '@angular/forms';
import {HttpClientModule} from '@angular/common/http';
import {BrowserModule} from '@angular/platform-browser';
import {BrowserAnimationsModule} from '@angular/platform-browser/animations';
import {LocationStrategy, HashLocationStrategy, DatePipe} from '@angular/common';
import {AppRoutingModule} from './app-routing.module';

import {AutoCompleteModule} from 'primeng/autocomplete';
import {ButtonModule} from 'primeng/button';
import {DatePickerModule} from 'primeng/datepicker';
import {ChartModule} from 'primeng/chart';
import {CheckboxModule} from 'primeng/checkbox';
import {ChipModule} from 'primeng/chip';
import {ConfirmDialogModule} from 'primeng/confirmdialog';
import {ConfirmPopupModule} from 'primeng/confirmpopup';
import {DialogModule} from 'primeng/dialog';
import {SelectModule} from 'primeng/select';
import {ToggleSwitchModule} from 'primeng/toggleswitch';
import {InputTextModule} from 'primeng/inputtext';
import {TextareaModule} from 'primeng/textarea';
import {ListboxModule} from 'primeng/listbox';
import {MenuModule} from 'primeng/menu';
import {MenubarModule} from 'primeng/menubar';
import {MultiSelectModule} from 'primeng/multiselect';
import {PopoverModule} from 'primeng/popover';
import {PaginatorModule} from 'primeng/paginator';
import {PanelModule} from 'primeng/panel';
import {PasswordModule} from 'primeng/password';
import {RadioButtonModule} from 'primeng/radiobutton';
import {RippleModule} from 'primeng/ripple';
import {TableModule} from 'primeng/table';
import {ToastModule} from 'primeng/toast';
import {TooltipModule} from 'primeng/tooltip';

import {AppComponent} from './app.component';
import {AppMainComponent} from './app.main.component';
import {AppConfigComponent} from './app.config.component';
import {AppNotfoundComponent} from './pages/app.notfound.component';
import {AppErrorComponent} from './pages/app.error.component';
import {AppAccessdeniedComponent} from './pages/app.accessdenied.component';
import {AppLoginComponent} from './pages/app.login.component';
import {AppMenuComponent} from './app.menu.component';
import {AppMenuitemComponent} from './app.menuitem.component';
import {AppRightMenuComponent} from './app.right-menu.component';
import {AppTopBarComponent} from './app.topbar.component';
import {AppFooterComponent} from './app.footer.component';
import {DashboardComponent} from './pages/dashboard/dashboard.component';

import {MenuService} from './app.menu.service';
import { ProfileComponent } from './pages/app.profile.component';
import { ReactiveFormsModule } from '@angular/forms';
import { CoursesComponent } from './pages/lookup/courses/courses.component';
import { CourseLevelsComponent } from './pages/lookup/course-levels/course-levels.component';
import { CourseTypesComponent } from './pages/lookup/course-types/course-types.component';
import { EventsComponent } from './pages/lookup/events/events.component';
import { FacultiesComponent } from './pages/lookup/faculties/faculties.component';
import { GendersComponent } from './pages/lookup/genders/genders.component';
import { InstitutionTypesComponent } from './pages/lookup/institution-types/institution-types.component';
import { NewsComponent } from './pages/lookup/news/news.component';
import { ProvincesComponent } from './pages/lookup/provinces/provinces.component';
import { TitlesComponent } from './pages/lookup/titles/titles.component';
import { CitiesComponent } from './pages/lookup/cities/cities.component';
import { UsersComponent } from './pages/users/users.component';
import { InstitutionRegistrationComponent } from './pages/institution-registration/institution-registration.component';
import { AllReportedInstitutionsComponent } from './pages/all-reported-institutions/all-reported-institutions.component';
import { RejectReasonsComponent } from './pages/lookup/reject-reasons/reject-reasons.component';
import { PendingInstitutionsComponent } from './pages/pending-institutions/pending-institutions.component';
import { MyReportedInstitutionsComponent } from './pages/my-reported-institutions/my-reported-institutions.component';
import { ApplicationConfiguarationComponent } from './pages/lookup/application-configuaration/application-configuaration.component';
import { LookupMenuComponent } from './pages/lookup/lookup-menu/lookup-menu.component';
import { ManageInstitutionComponent } from './pages/manage-institution/manage-institution.component';
import { InstitutionDetailsComponent } from './pages/manage-institution/institution-details/institution-details.component';
import { AddressDetailsComponent } from './pages/manage-institution/address-details/address-details.component';
import { CourseDetailsComponent } from './pages/manage-institution/course-details/course-details.component';
import { ConfirmInstitutionDetailsComponent } from './pages/manage-institution/confirm-institution-details/confirm-institution-details.component';
import { ReportedInstViewComponent } from './pages/reported-inst-view/reported-inst-view.component';
import { PendingApprovalViewComponent } from './pages/pending-approval-view/pending-approval-view.component';
import { InstitutionPrioritisationComponent } from './pages/institution-prioritisation/institution-prioritisation.component';
@NgModule({
    imports: [

        BrowserModule,
        FormsModule,
        AppRoutingModule,
        HttpClientModule,
        BrowserAnimationsModule,
        AutoCompleteModule,
        ButtonModule,
        DatePickerModule,
        ChartModule,
        CheckboxModule,
        ChipModule,

        ConfirmDialogModule,
        ConfirmPopupModule,
        DialogModule,
        SelectModule,
        ToggleSwitchModule,
        InputTextModule,
        TextareaModule,

        ListboxModule,
        MenuModule,
        MenubarModule,

        MultiSelectModule,
        PopoverModule,
        PaginatorModule,
        PanelModule,
        PasswordModule,
        RadioButtonModule,
        RippleModule,

        TableModule,

        ToastModule,
        TooltipModule,
        ReactiveFormsModule,
    ],
    declarations: [
        AppComponent,
        AppMainComponent,
        AppMenuComponent,
        AppMenuitemComponent,
        AppRightMenuComponent,
        AppTopBarComponent,
        AppFooterComponent,
        DashboardComponent,
        AppNotfoundComponent,
        AppErrorComponent,
        AppAccessdeniedComponent,
        AppLoginComponent,
        ProfileComponent,
        AppConfigComponent,
        CitiesComponent,
        CoursesComponent,
        CourseLevelsComponent,
        CourseTypesComponent,
        EventsComponent,
        FacultiesComponent,
        GendersComponent,
        InstitutionTypesComponent,
        NewsComponent,
        ProvincesComponent,
        TitlesComponent,
        UsersComponent,
        InstitutionRegistrationComponent,
        AllReportedInstitutionsComponent,
        RejectReasonsComponent,
        PendingInstitutionsComponent,
        MyReportedInstitutionsComponent,
        ApplicationConfiguarationComponent,
        LookupMenuComponent,
        ManageInstitutionComponent,
        InstitutionDetailsComponent,
        AddressDetailsComponent,
        CourseDetailsComponent,
        ConfirmInstitutionDetailsComponent,
        ReportedInstViewComponent,
        PendingApprovalViewComponent,
        InstitutionPrioritisationComponent
    ],
    providers: [
        providePrimeNG({theme:{preset:TertiaryPreset,options:{darkModeSelector:false}},ripple:true}),
        {provide: LocationStrategy, useClass: HashLocationStrategy},
        MenuService, DatePipe
    ],
    bootstrap: [AppComponent]

})
export class AppModule {
}
