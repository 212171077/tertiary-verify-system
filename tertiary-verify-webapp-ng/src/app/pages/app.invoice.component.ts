import {Component} from '@angular/core';

@Component({
    standalone: false,
    templateUrl: './app.invoice.component.html'
})
export class AppInvoiceComponent {

    print() {
        window.print();
    }
}
