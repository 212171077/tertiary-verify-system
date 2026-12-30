import { latestNotificationProvider } from 'src/app/service/latest-notification.service';
import { Component } from '@angular/core';
import { ConfirmationService } from 'primeng/api';
import { ContentLookupEditor } from '../content-lookup/content-lookup';

@Component({
    standalone: false,
    selector: 'app-events',
    templateUrl: '../content-lookup/content-lookup.component.html',
    providers: [latestNotificationProvider, ConfirmationService]
})
export class EventsComponent extends ContentLookupEditor {
    protected readonly kind = 'event' as const;
}
