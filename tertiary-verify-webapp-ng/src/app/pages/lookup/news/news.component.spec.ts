import { ComponentFixture, TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { of } from 'rxjs';
import { SessionService } from 'src/app/service/session.service';
import { TertiaryVerifyService } from 'src/app/service/tertiary-verify.service';
import { NewsComponent } from './news.component';

describe('NewsComponent', () => {
  let component: NewsComponent;
  let fixture: ComponentFixture<NewsComponent>;
  const read = jasmine.createSpy('lookupGenericGet').and.returnValue(of([]));

  beforeEach(async () => {
    read.calls.reset();
    await TestBed.configureTestingModule({
      declarations: [NewsComponent],
      providers: [
        provideRouter([]),
        {provide: SessionService, useValue: {getLoginObject: () => ({token:'test',roles:['ROLE_ADMIN']})}},
        {provide: TertiaryVerifyService, useValue: {lookupGenericGet: read}}
      ]
    }).overrideComponent(NewsComponent, {set:{template:''}}).compileComponents();

    fixture = TestBed.createComponent(NewsComponent);
    component = fixture.componentInstance;
    fixture.detectChanges();
  });

  it('loads the news endpoint and prevents empty submissions', () => {
    expect(read).toHaveBeenCalledWith('test','find_all_news');
    expect(component.valid()).toBeFalse();
  });

  it('accepts a valid editor and clears it on cancellation', () => {
    component.updateData({id:1,code:'NEWS',title:'Test',subTitle:'Subtitle',description:'A news item',
      imageUrl:'profile.png',active:false});
    expect(component.valid()).toBeTrue();
    expect(component.editor.active).toBeFalse();
    component.clearData();
    expect(component.editor.id).toBeNull();
    expect(component.valid()).toBeFalse();
  });
});
