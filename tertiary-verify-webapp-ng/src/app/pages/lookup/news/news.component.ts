import { latestNotificationProvider } from 'src/app/service/latest-notification.service';
import { Component } from '@angular/core';
import { ConfirmationService } from 'primeng/api';
import { ContentLookupEditor } from '../content-lookup/content-lookup';

@Component({
    standalone: false,
    selector: 'app-news',
    templateUrl: '../content-lookup/content-lookup.component.html',
    providers: [latestNotificationProvider, ConfirmationService]
})
export class NewsComponent extends ContentLookupEditor {
    protected readonly kind = 'news' as const;
}
