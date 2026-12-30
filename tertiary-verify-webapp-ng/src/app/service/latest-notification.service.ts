import { Injectable, Provider } from '@angular/core';
import { MessageService, ToastMessageOptions } from 'primeng/api';

/**
 * Screen-scoped toast policy: show the latest action result, never stack stale
 * results. The existing PrimeNG outlets keep their keys, close buttons and
 * lifetimes; the scope also prevents notifications leaking across routes.
 */
@Injectable()
export class LatestNotificationService extends MessageService {
    override add(message: ToastMessageOptions): void {
        if (!message) return;
        this.clear();
        // A fresh instance also resets the timeout for repeated feedback.
        super.add({ ...message });
    }

    override addAll(messages: ToastMessageOptions[]): void {
        if (messages?.length) this.add(messages[messages.length - 1]);
    }
}

/** Provide locally beside the screen's toast and action handlers. */
export const latestNotificationProvider: Provider = {
    provide: MessageService,
    useClass: LatestNotificationService
};
