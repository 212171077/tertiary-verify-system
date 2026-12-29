import { Directive, ElementRef, ViewChild, inject } from '@angular/core';
import { NgForm } from '@angular/forms';
import { Router } from '@angular/router';
import { ConfirmationService, MessageService } from 'primeng/api';
import { Table } from 'primeng/table';
import { SessionService } from 'src/app/service/session.service';
import { TertiaryVerifyService } from 'src/app/service/tertiary-verify.service';

type LookupKind = 'event' | 'faculty' | 'news';
type Editor = {
  id: number | null;
  code: string;
  title: string;
  subTitle: string;
  description: string;
  imageUrl: string;
  dateAndTime: string;
  active: boolean;
  location: string;
};

/** Shared workflow for administrative content lookups. Every save/delete is backed by the API. */
@Directive()
export abstract class ContentLookupEditor {
  protected abstract readonly kind: LookupKind;
  private readonly session = inject(SessionService);
  private readonly service = inject(TertiaryVerifyService);
  private readonly messages = inject(MessageService);
  private readonly confirmations = inject(ConfirmationService);
  private readonly router = inject(Router);
  private readonly host = inject(ElementRef<HTMLElement>);

  @ViewChild('searchInput') searchInput?: ElementRef<HTMLInputElement>;
  @ViewChild('editorForm') editorForm?: NgForm;

  dataList: any[] = [];
  editor = this.emptyEditor();
  loading = true;
  busy = false;
  loadError = '';
  formError = '';
  canManage = false;

  get heading(): string {
    return ({event: 'Events', faculty: 'Faculties', news: 'News'})[this.kind];
  }
  get singular(): string {
    return ({event: 'Event', faculty: 'Faculty', news: 'News item'})[this.kind];
  }
  get isEvent(): boolean { return this.kind === 'event'; }
  get isFaculty(): boolean { return this.kind === 'faculty'; }
  get listEndpoint(): string {
    return ({event: 'find_all_events', faculty: 'find_all_faculties', news: 'find_all_news'})[this.kind];
  }
  get primaryField(): string { return this.isFaculty ? 'description' : 'title'; }
  get filterFields(): string[] {
    return this.isFaculty ? ['code', 'description'] : ['code', 'title', 'subTitle', 'description', 'location'];
  }
  get colspan(): number {
    return this.isFaculty ? 5 : this.isEvent ? 11 : 9;
  }

  ngOnInit(): void {
    const login = this.session.getLoginObject();
    if (!login?.token) {
      this.router.navigate(['/login']);
      return;
    }
    const roles: string[] = login.roles ?? [];
    this.canManage = roles.some(role => role === 'ROLE_ADMIN' || role === 'ADMIN');
    this.loadData();
  }

  private emptyEditor(): Editor {
    return {id: null, code: '', title: '', subTitle: '', description: '', imageUrl: '',
      dateAndTime: '', active: true, location: ''};
  }

  clearData(): void {
    this.editor = this.emptyEditor();
    this.formError = '';
    this.editorForm?.resetForm(this.editor);
  }

  updateData(row: any): void {
    this.formError = '';
    this.editor = {
      ...this.emptyEditor(),
      id: row.id, code: row.code ?? '', title: row.title ?? '', subTitle: row.subTitle ?? '',
      description: row.description ?? '',
      // Event responses retain a display URL for existing clients plus the unprefixed stored reference.
      imageUrl: (this.isEvent ? row.imagePath ?? '' : row.imageUrl) ?? '',
      dateAndTime: this.toDateInput(row.dateAndTimeInput ?? row.dateAndTime),
      active: row.active === true, location: row.location ?? '',
    };
    this.host.nativeElement.querySelector('#mainForm')?.scrollIntoView({behavior: 'smooth', block: 'start'});
  }

  private toDateInput(value: string | null): string {
    if (!value) return '';
    return String(value).replace(' ', 'T').slice(0, 19);
  }

  private datePayload(): string {
    const value = this.editor.dateAndTime.replace('T', ' ');
    return value.length === 16 ? value + ':00' : value;
  }

  valid(): boolean {
    const field = this.editor;
    if (!field.code.trim() || field.code.trim().length > 10 ||
        !field.description.trim() || (this.isFaculty && field.description.trim().length > 100)) return false;
    if (this.isFaculty) return true;
    if ([field.title, field.subTitle].some(value => !value.trim() || value.trim().length > 500)) return false;
    if (field.imageUrl.trim().length > 500 || (!this.isEvent && field.active && !field.imageUrl.trim())) return false;
    return !this.isEvent || (!!field.dateAndTime && !!field.location.trim() && field.location.trim().length <= 500);
  }

  private errorMessage(error: any, fallback: string): string {
    return error?.error?.message?.trim() || fallback;
  }

  loadData(): void {
    this.loading = true;
    this.loadError = '';
    this.service.lookupGenericGet(this.session.getLoginObject().token, this.listEndpoint).subscribe({
      next: (response: any) => {
        this.dataList = Array.isArray(response) ? response : [];
        this.loading = false;
      },
      error: (error) => {
        this.loading = false;
        if (error.status === 401 || error.status === 403 || error.status === 402) {
          this.router.navigate(['/access']);
          return;
        }
        this.loadError = this.errorMessage(error, 'Unable to load records. Please retry.');
      }
    });
  }

  saveData(): void {
    if (!this.canManage || this.busy || !this.valid()) return;
    this.busy = true;
    this.formError = '';
    const e = this.editor;
    const request: any = {id: e.id, code: e.code.trim(), description: e.description.trim()};
    if (!this.isFaculty) Object.assign(request, {title: e.title.trim(), subTitle: e.subTitle.trim(),
      imageUrl: e.imageUrl.trim(), active: e.active});
    if (this.isEvent) Object.assign(request, {dateAndTime: this.datePayload(), location: e.location.trim()});
    this.service.lookupGenericPost(request, this.session.getLoginObject().token, 'save_' + this.kind).subscribe({
      next: (result: any) => {
        this.busy = false;
        if (result?.success === false) {
          this.formError = result.message || 'Unable to save record.';
          return;
        }
        this.messages.add({key: 'tst', severity: 'success', summary: 'Saved', detail: this.singular + ' saved successfully.'});
        this.clearData();
        this.loadData();
      },
      error: error => {
        this.busy = false;
        this.formError = this.errorMessage(error, 'Unable to save record. Please retry.');
      }
    });
  }

  clear(table: Table): void {
    table.clear();
    if (this.searchInput) this.searchInput.nativeElement.value = '';
  }

  deleteData(event: Event, row: any): void {
    if (!this.canManage || this.busy) return;
    this.confirmations.confirm({
      key: 'confirm2',
      target: event.currentTarget as EventTarget,
      message: 'Are you sure you want to delete this record?',
      icon: 'pi pi-exclamation-triangle',
      accept: () => {
        this.busy = true;
        this.service.lookupGenericDelete(this.session.getLoginObject().token, 'delete_' + this.kind + '/' + row.id).subscribe({
          next: (result: any) => {
            this.busy = false;
            if (result?.success === false) {
              this.messages.add({key: 'tst', severity: 'error', summary: 'Delete failed', detail: result.message || 'Unable to delete record.'});
              return;
            }
            if (this.editor.id === row.id) this.clearData();
            this.messages.add({key: 'tst', severity: 'success', summary: 'Deleted', detail: this.singular + ' deleted successfully.'});
            this.loadData();
          },
          error: error => {
            this.busy = false;
            this.messages.add({key: 'tst', severity: 'error', summary: 'Delete failed',
              detail: this.errorMessage(error, 'Unable to delete record. Please retry.')});
          }
        });
      }
    });
  }
}
