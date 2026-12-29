import { Component, OnInit, DestroyRef } from "@angular/core";
import { takeUntilDestroyed } from "@angular/core/rxjs-interop";
import { MenuItem } from "primeng/api";
import { EventService } from "../service/eventservice";
import { ProductService } from "../service/productservice";
// @fullcalendar plugins
import dayGridPlugin from "@fullcalendar/daygrid";
import interactionPlugin from "@fullcalendar/interaction";
import timeGridPlugin from "@fullcalendar/timegrid";
import { TertiaryVerifyService } from "src/app/service/tertiary-verify.service";
import { SessionService } from "src/app/service/session.service";

@Component({
    standalone: false,
  templateUrl: "./dashboard.component.html",
  styleUrls: ["../../../assets/demo/badges.scss"],
  styles: [
    `
      @media screen and (max-width: 960px) {
        :host ::ng-deep .fc-header-toolbar {
          display: flex;
          flex-wrap: wrap;

          .fc-dayGridMonth-button {
            margin-top: 1rem;
          }
          .fc-timeGridWeek-button {
            margin-top: 1rem;
          }
          .fc-timeGridDay-button {
            margin-top: 1rem;
          }
        }
      }
    `,
  ],
})
export class DashboardDemoComponent implements OnInit {
  cardsReport: any;
  mailLogList: any;
  pendingEmailList: any;
  taskChartData: any;
  chartData: any;
  chartOptions: any;
  loadingMailLogList: boolean;
  loadingCardsReport: boolean;
  loadingPendingEmail: boolean;
  loadingTaskChartData: boolean;
  barGraphStatsOptions: any;
  barGraphStatsData: any;
  currentYear: number;
  barGraphStatsDataForToday: any;
  barGraphStatsDataForCurrentMon: any;
  noYearlyStats: boolean;
  noDailyStats: boolean;
  noMonthlyStats: boolean;
  canViewMailLogs = false;
  pollErrors: Record<string, boolean> = {};

  constructor(
    private tertiaryVerifyService: TertiaryVerifyService,
    private sessionService: SessionService,
    private destroyRef: DestroyRef
  ) {}

  ngOnInit() {
    this.loadBarGraphStarts();
    this.initLineChartStarts();
    this.currentYear = new Date().getFullYear();

    this.loadingMailLogList = true;
    this.loadingCardsReport = true;
    this.loadingPendingEmail = true;
    this.loadingTaskChartData = true;
    this.noYearlyStats = true;
    this.noDailyStats = true;
    this.noMonthlyStats = true;

    const session = this.sessionService.getLoginObject();
    this.canViewMailLogs = (session?.roles || []).some(role => role === 'ROLE_ADMIN' || role === 'ADMIN');
    const poll = (request, key: string, update: (value: any, failed: boolean) => void) => {
      request.pipe(takeUntilDestroyed(this.destroyRef)).subscribe(({value,failed}) => {
        this.pollErrors[key] = failed;
        update(value,failed);
      });
    };
    poll(this.tertiaryVerifyService.startPollingDashboardCardsReport(session.token), 'cards', (value,failed) => {
      this.loadingCardsReport = false;
      if(!failed) this.cardsReport = value;
    });
    if (this.canViewMailLogs) {
      poll(this.tertiaryVerifyService.startPollingAllMailLogs(session.token), 'mail', (value,failed) => {
        this.loadingMailLogList = false;
        if(!failed) this.mailLogList = value;
      });
      poll(this.tertiaryVerifyService.startPollingPendingMail(session.token), 'pending', (value,failed) => {
        this.loadingPendingEmail = false;
        if(!failed) this.pendingEmailList = value;
      });
    }
    poll(this.tertiaryVerifyService.startPollingUserTaskChart(session.id,session.token), 'tasks', (value,failed) => {
      this.loadingTaskChartData = false;
      if(!failed) {
        const chart = value?.pieChartData;
        const colors = ['#337e59', '#79b7a0', '#cf9a42', '#39779e', '#9b6c97', '#879eaa'];
        const labels = Array.isArray(chart?.labels) ? chart.labels : [];
        this.taskChartData = chart ? {
          ...value,
          chartOptions: {...(value.chartOptions || {}), animation: false},
          pieChartData: {...chart, datasets: (chart.datasets || []).map(dataset => ({
            ...dataset, backgroundColor: (dataset.data || []).map((_, i) => {
              const label = String(labels[i] || '').toLowerCase();
              return label.includes('closed') || label.includes('complete') ? '#337e59'
                : label.includes('open') || label.includes('pending') ? '#cf9a42' : colors[i % colors.length];
            }), borderColor: '#fff', borderWidth: 2
          }))}
        } : value;
      }
    });
    poll(this.tertiaryVerifyService.startPollingLineChartStarts(session.token), 'year', (value,failed) => {
      if (!failed) { this.currentYear = new Date().getFullYear(); this.chartData=value; this.noYearlyStats=value==null; }
    });
    poll(this.tertiaryVerifyService.startPollingBarChartStartsForCurrentDay(session.token), 'day', (value,failed) => {
      if (!failed) { this.barGraphStatsDataForToday=value; this.noDailyStats=value==null; }
    });
    poll(this.tertiaryVerifyService.startPollingBarChartStartsForCurrentMonth(session.token), 'month', (value,failed) => {
      if (!failed) { this.barGraphStatsDataForCurrentMon=value; this.noMonthlyStats=value==null; }
    });
  }

  initLineChartStarts() {
    this.chartData = {
      labels: [
        "Jan",
        "Feb",
        "Mar",
        "Apr",
        "May",
        "Jun",
        "Jul",
        "Aug",
        "Sep",
        "Oct",
        "Nov",
        "Dec",
      ],
    };

    this.chartOptions = {
      responsive: true,
      hover: {
        mode: "index",
      },
      scales: {
        x: {
          display: true,
          scaleLabel: {
            display: true,
            labelString: "Month",
          },
        },
        y: {
          display: true,
          scaleLabel: {
            display: true,
            labelString: "Value",
          },
        },
      },
    };
  }

  loadBarGraphStarts() {
    const documentStyle = getComputedStyle(document.documentElement);
    const textColor = documentStyle.getPropertyValue("--text-color");
    const textColorSecondary = documentStyle.getPropertyValue(
      "--text-color-secondary"
    );
    const surfaceBorder = documentStyle.getPropertyValue("--surface-border");

    this.barGraphStatsDataForToday = {
      labels: ["Loading...", "Loading...", "Loading...", "Loading..."],
      datasets: [
        {
          label: "Today's App Usage Statistics",
          data: [0, 0, 0, 0],
          backgroundColor: [
            "rgba(255, 159, 64, 0.2)",
            "rgba(75, 192, 192, 0.2)",
            "rgba(54, 162, 235, 0.2)",
            "rgba(153, 102, 255, 0.2)",
          ],
          borderColor: [
            "rgb(255, 159, 64)",
            "rgb(75, 192, 192)",
            "rgb(54, 162, 235)",
            "rgb(153, 102, 255)",
          ],
          borderWidth: 1,
        },
      ],
    };

    const monthName = new Date().toLocaleString("default", { month: "long" });

    this.barGraphStatsDataForCurrentMon = {
      labels: ["Loading...", "Loading...", "Loading...", "Loading..."],
      datasets: [
        {
          label: monthName + "'s App Usage Statistics",
          data: [0, 0, 0, 0],
          backgroundColor: [
            "rgba(255, 159, 64, 0.2)",
            "rgba(75, 192, 192, 0.2)",
            "rgba(54, 162, 235, 0.2)",
            "rgba(153, 102, 255, 0.2)",
          ],
          borderColor: [
            "rgb(255, 159, 64)",
            "rgb(75, 192, 192)",
            "rgb(54, 162, 235)",
            "rgb(153, 102, 255)",
          ],
          borderWidth: 1,
        },
      ],
    };

    this.barGraphStatsOptions = {
      maintainAspectRatio: false,
      aspectRatio: 0.8,
      plugins: {
        legend: {
          labels: {
            color: textColor,
          },
        },
      },
      scales: {
        y: {
          beginAtZero: true,
          ticks: {
            color: textColorSecondary,
          },
          grid: {
            color: surfaceBorder,
            drawBorder: false,
          },
        },
        x: {
          ticks: {
            color: textColorSecondary,
            font: {
              weight: 500,
            },
          },
          grid: {
            color: surfaceBorder,
            drawBorder: false,
          },
        },
      },
    };
  }
}
