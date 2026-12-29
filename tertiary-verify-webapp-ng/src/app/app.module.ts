
import {NgModule} from '@angular/core';
import {providePrimeNG} from 'primeng/config';
import Aura from '@primeuix/themes/aura';
import {definePreset} from '@primeuix/themes';
import {InputGroupModule} from 'primeng/inputgroup';
import {InputGroupAddonModule} from 'primeng/inputgroupaddon';

const TertiaryPreset = definePreset(Aura, {semantic: {primary: {50:'{green.50}',100:'{green.100}',200:'{green.200}',300:'{green.300}',400:'{green.400}',500:'{green.500}',600:'{green.600}',700:'{green.700}',800:'{green.800}',900:'{green.900}',950:'{green.950}'}}});
import {FormsModule} from '@angular/forms';
import {HttpClientModule} from '@angular/common/http';
import {BrowserModule} from '@angular/platform-browser';
import {BrowserAnimationsModule} from '@angular/platform-browser/animations';
import {LocationStrategy, HashLocationStrategy, DatePipe} from '@angular/common';
import {AppRoutingModule} from './app-routing.module';

import {AccordionModule} from 'primeng/accordion';
import {AutoCompleteModule} from 'primeng/autocomplete';
import {AvatarModule} from 'primeng/avatar';
import {AvatarGroupModule} from 'primeng/avatargroup';
import {BadgeModule} from 'primeng/badge';
import {BreadcrumbModule} from 'primeng/breadcrumb';
import {ButtonModule} from 'primeng/button';
import {DatePickerModule} from 'primeng/datepicker';
import {CardModule} from 'primeng/card';
import {CarouselModule} from 'primeng/carousel';
import {CascadeSelectModule} from 'primeng/cascadeselect';
import {ChartModule} from 'primeng/chart';
import {CheckboxModule} from 'primeng/checkbox';
import {ChipModule} from 'primeng/chip';
import {ConfirmDialogModule} from 'primeng/confirmdialog';
import {ConfirmPopupModule} from 'primeng/confirmpopup';
import {ColorPickerModule} from 'primeng/colorpicker';
import {ContextMenuModule} from 'primeng/contextmenu';
import {DataViewModule} from 'primeng/dataview';
import {DialogModule} from 'primeng/dialog';
import {DividerModule} from 'primeng/divider';
import {SelectModule} from 'primeng/select';
import {FieldsetModule} from 'primeng/fieldset';
import {FileUploadModule} from 'primeng/fileupload';
import {GalleriaModule} from 'primeng/galleria';
import {ImageModule} from 'primeng/image';
import {InplaceModule} from 'primeng/inplace';
import {InputNumberModule} from 'primeng/inputnumber';
import {InputMaskModule} from 'primeng/inputmask';
import {ToggleSwitchModule} from 'primeng/toggleswitch';
import {InputTextModule} from 'primeng/inputtext';
import {FloatLabelModule} from 'primeng/floatlabel';
import {TextareaModule} from 'primeng/textarea';
import {KnobModule} from 'primeng/knob';
import {ListboxModule} from 'primeng/listbox';
import {MegaMenuModule} from 'primeng/megamenu';
import {MenuModule} from 'primeng/menu';
import {MenubarModule} from 'primeng/menubar';
import {MessageModule} from 'primeng/message';
import {MultiSelectModule} from 'primeng/multiselect';
import {OrderListModule} from 'primeng/orderlist';
import {OrganizationChartModule} from 'primeng/organizationchart';
import {PopoverModule} from 'primeng/popover';
import {PaginatorModule} from 'primeng/paginator';
import {PanelModule} from 'primeng/panel';
import {PanelMenuModule} from 'primeng/panelmenu';
import {PasswordModule} from 'primeng/password';
import {PickListModule} from 'primeng/picklist';
import {ProgressBarModule} from 'primeng/progressbar';
import {RadioButtonModule} from 'primeng/radiobutton';
import {RatingModule} from 'primeng/rating';
import {RippleModule} from 'primeng/ripple';
import {ScrollPanelModule} from 'primeng/scrollpanel';
import {ScrollTopModule} from 'primeng/scrolltop';
import {SelectButtonModule} from 'primeng/selectbutton';
import {DrawerModule} from 'primeng/drawer';
import {SkeletonModule} from 'primeng/skeleton';
import {SliderModule} from 'primeng/slider';
import {SplitButtonModule} from 'primeng/splitbutton';
import {SplitterModule} from 'primeng/splitter';
import {StepperModule} from 'primeng/stepper';
import {TableModule} from 'primeng/table';
import {TabsModule} from 'primeng/tabs';
import {TagModule} from 'primeng/tag';
import {TerminalModule} from 'primeng/terminal';
import {TieredMenuModule} from 'primeng/tieredmenu';
import {TimelineModule} from 'primeng/timeline';
import {ToastModule} from 'primeng/toast';
import {ToggleButtonModule} from 'primeng/togglebutton';
import {ToolbarModule} from 'primeng/toolbar';
import {TooltipModule} from 'primeng/tooltip';
import {TreeModule} from 'primeng/tree';
import {TreeTableModule} from 'primeng/treetable';
import {ScrollerModule} from 'primeng/scroller';
import {FullCalendarModule} from '@fullcalendar/angular';

import {AppComponent} from './app.component';
import {AppCodeModule} from './blocks/app-code/app.code.component';
import {AppMainComponent} from './app.main.component';
import {AppConfigComponent} from './app.config.component';
import {AppCrudComponent} from './pages/app.crud.component';
import {AppCalendarComponent} from './pages/app.calendar.component';
import {AppTimelineDemoComponent} from './pages/app.timelinedemo.component';
import {AppNotfoundComponent} from './pages/app.notfound.component';
import {AppErrorComponent} from './pages/app.error.component';
import {AppAccessdeniedComponent} from './pages/app.accessdenied.component';
import {AppLoginComponent} from './pages/app.login.component';
import {AppMenuComponent} from './app.menu.component';
import {AppMenuitemComponent} from './app.menuitem.component';
import {AppRightMenuComponent} from './app.right-menu.component';
import {AppTopBarComponent} from './app.topbar.component';
import {AppFooterComponent} from './app.footer.component';
import {FormLayoutDemoComponent} from './demo/view/formlayoutdemo.component';
import {FloatLabelDemoComponent} from './demo/view/floatlabeldemo.component';
import {InvalidStateDemoComponent} from './demo/view/invalidstatedemo.component';
import {InputDemoComponent} from './demo/view/inputdemo.component';
import {ButtonDemoComponent} from './demo/view/buttondemo.component';
import {TableDemoComponent} from './demo/view/tabledemo.component';
import {ListDemoComponent} from './demo/view/listdemo.component';
import {TreeDemoComponent} from './demo/view/treedemo.component';
import {PanelsDemoComponent} from './demo/view/panelsdemo.component';
import {OverlaysDemoComponent} from './demo/view/overlaysdemo.component';
import {MediaDemoComponent} from './demo/view/mediademo.component';
import {MenusComponent} from './demo/view/menus/menus.component';
import {MessagesDemoComponent} from './demo/view/messagesdemo.component';
import {MiscDemoComponent} from './demo/view/miscdemo.component';
import {EmptyDemoComponent} from './demo/view/emptydemo.component';
import {ChartsDemoComponent} from './demo/view/chartsdemo.component';
import {FileDemoComponent} from './demo/view/filedemo.component';
import {DashboardDemoComponent} from './demo/view/dashboarddemo.component';
import {DocumentationComponent} from './demo/view/documentation.component';
import {IconsComponent} from './utilities/icons.component';
import {BlocksComponent} from './blocks/blocks/blocks.component';
import {BlockViewer} from './blocks/blockviewer/blockviewer.component';
import {AppHelpComponent} from './pages/app.help.component';
import {AppInvoiceComponent} from './pages/app.invoice.component';

import {CountryService} from './demo/service/countryservice';
import {EventService} from './demo/service/eventservice';
import {NodeService} from './demo/service/nodeservice';
import {MenuService} from './app.menu.service';
import {CustomerService} from './demo/service/customerservice';
import {PhotoService} from './demo/service/photoservice';
import {ProductService} from './demo/service/productservice';
import {IconService} from './demo/service/iconservice';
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
        AppCodeModule,
        HttpClientModule,
        BrowserAnimationsModule,
        AccordionModule,
        AutoCompleteModule,
        AvatarModule,
        AvatarGroupModule,
        BadgeModule,
        BreadcrumbModule,
        ButtonModule,
        DatePickerModule,
        CardModule,
        CarouselModule,
        CascadeSelectModule,
        ChartModule,
        CheckboxModule,
        ChipModule,

        ConfirmDialogModule,
        FullCalendarModule,
        ConfirmPopupModule,
        ColorPickerModule,
        ContextMenuModule,
        DataViewModule,
        DialogModule,
        DividerModule,
        SelectModule,
        FieldsetModule,
        FileUploadModule,
        GalleriaModule,
        ImageModule,
        InplaceModule,
        InputNumberModule,
        InputMaskModule,
        ToggleSwitchModule,
        InputTextModule,
        FloatLabelModule,
        TextareaModule,
        KnobModule,

        ListboxModule,
        MegaMenuModule,
        MenuModule,
        MenubarModule,
        MessageModule,

        MultiSelectModule,
        OrderListModule,
        OrganizationChartModule,
        PopoverModule,
        PaginatorModule,
        PanelModule,
        PanelMenuModule,
        PasswordModule,
        PickListModule,
        ProgressBarModule,
        RadioButtonModule,
        RatingModule,
        RippleModule,
        ScrollPanelModule,
        ScrollTopModule,
        SelectButtonModule,
        DrawerModule,
        SkeletonModule,

        SliderModule,
        SplitButtonModule,
        SplitterModule,
        StepperModule,
        TableModule,

        TabsModule,
        TagModule,
        TerminalModule,
        TimelineModule,
        TieredMenuModule,
        ToastModule,
        ToggleButtonModule,
        ToolbarModule,
        TooltipModule,
        TreeModule,
        TreeTableModule,
        ScrollerModule,
        ReactiveFormsModule,
        InputGroupModule,
        InputGroupAddonModule
    ],
    declarations: [
        AppComponent,
        AppMainComponent,
        AppMenuComponent,
        AppMenuitemComponent,
        AppRightMenuComponent,
        AppTopBarComponent,
        AppFooterComponent,
        DashboardDemoComponent,
        FormLayoutDemoComponent,
        FloatLabelDemoComponent,
        InvalidStateDemoComponent,
        InputDemoComponent,
        ButtonDemoComponent,
        TableDemoComponent,
        ListDemoComponent,
        TreeDemoComponent,
        PanelsDemoComponent,
        OverlaysDemoComponent,
        MediaDemoComponent,
        MenusComponent,
        MessagesDemoComponent,
        MiscDemoComponent,
        ChartsDemoComponent,
        EmptyDemoComponent,
        FileDemoComponent,
        DocumentationComponent,
        IconsComponent,
        AppCrudComponent,
        AppCalendarComponent,
        AppTimelineDemoComponent,
        AppNotfoundComponent,
        AppErrorComponent,
        AppAccessdeniedComponent,
        AppLoginComponent,
        BlockViewer,
        BlocksComponent,
        AppHelpComponent,
        AppInvoiceComponent,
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
        CountryService, CustomerService, EventService, IconService, NodeService,
        PhotoService, ProductService, MenuService,DatePipe
    ],
    bootstrap: [AppComponent]

})
export class AppModule {
}
