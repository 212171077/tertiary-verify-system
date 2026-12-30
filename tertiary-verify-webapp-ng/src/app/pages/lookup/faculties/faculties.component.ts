import { latestNotificationProvider } from 'src/app/service/latest-notification.service';
import { Component } from '@angular/core';
import { ConfirmationService } from 'primeng/api';
import { ContentLookupEditor } from '../content-lookup/content-lookup';

@Component({
    standalone: false,
    selector: 'app-faculties',
    templateUrl: '../content-lookup/content-lookup.component.html',
    providers: [latestNotificationProvider, ConfirmationService]
})
export class FacultiesComponent extends ContentLookupEditor {
    protected readonly kind = 'faculty' as const;
}
