import { Component } from '@angular/core';
import { ConfirmationService, MessageService } from 'primeng/api';
import { ContentLookupEditor } from '../content-lookup/content-lookup';

@Component({
    standalone: false,
    selector: 'app-faculties',
    templateUrl: '../content-lookup/content-lookup.component.html',
    providers: [MessageService, ConfirmationService]
})
export class FacultiesComponent extends ContentLookupEditor {
    protected readonly kind = 'faculty' as const;
}
