import { latestNotificationProvider } from 'src/app/service/latest-notification.service';
import {Component} from '@angular/core';
import {MessageService} from 'primeng/api';

@Component({
    standalone: false,
    templateUrl: './filedemo.component.html',
    providers: [latestNotificationProvider]
})
export class FileDemoComponent {

    uploadedFiles: any[] = [];

    constructor(private messageService: MessageService) {}

    onUpload(event) {
        for (const file of event.files) {
            this.uploadedFiles.push(file);
        }

        this.messageService.add({severity: 'info', summary: 'Success', detail: 'File Uploaded'});
    }

    onBasicUpload(event) {
        this.messageService.add({severity: 'info', summary: 'Success', detail: 'File Uploaded with Basic Mode'});
    }
}
