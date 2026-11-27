import { LightningElement, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { refreshApex } from '@salesforce/apex';
import getDashboard from '@salesforce/apex/NonprofitDashboardController.getDashboard';

const RANGE_OPTIONS = [
    { label: 'Last 6 months', value: '6' },
    { label: 'Last 12 months', value: '12' },
    { label: 'Last 24 months', value: '24' }
];

const money = new Intl.NumberFormat('en-US', { style: 'currency', currency: 'USD', maximumFractionDigits: 0 });
const dateTime = new Intl.DateTimeFormat('en-US', { weekday: 'short', month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' });

export function fmtMoney(value) {
    return money.format(value || 0);
}

export function fmtHours(value) {
    const n = Number(value || 0);
    return `${Number.isInteger(n) ? n : n.toFixed(1)} h`;
}

export default class NonprofitDashboard extends NavigationMixin(LightningElement) {
    rangeOptions = RANGE_OPTIONS;
    range = '12';
    data;
    error;
    wiredResult;

    @wire(getDashboard, { months: '$months' })
    wiredDashboard(result) {
        this.wiredResult = result;
        if (result.data) {
            this.data = result.data;
            this.error = undefined;
        } else if (result.error) {
            this.error = result.error;
            this.data = undefined;
        }
    }

    get months() {
        return parseInt(this.range, 10);
    }

    get loading() {
        return !this.data && !this.error;
    }

    get errorMessage() {
        const body = this.error && this.error.body;
        return (body && body.message) || 'Could not load the dashboard.';
    }

    get kpis() {
        if (!this.data) {
            return [];
        }
        const d = this.data;
        return [
            { key: 'hours', label: 'Volunteer hours', value: fmtHours(d.volunteerHours) },
            { key: 'volunteers', label: 'Active volunteers', value: String(d.activeVolunteers) },
            { key: 'fill', label: 'Next 30 days filled', value: `${d.upcomingFillRate || 0}%` },
            { key: 'giving', label: 'Total giving', value: fmtMoney(d.totalGiving) },
            { key: 'retention', label: 'Donor retention', value: d.retentionRate === null || d.retentionRate === undefined ? 'n/a' : `${d.retentionRate}%` },
            { key: 'lapsed', label: 'Lapsed donors', value: String(d.lapsedCount) }
        ];
    }

    get months12() {
        if (!this.data) {
            return [];
        }
        const buckets = this.data.givingByMonth || [];
        const max = Math.max(1, ...buckets.map((b) => b.total || 0));
        return buckets.map((b) => {
            const oneTimePct = Math.round(((b.oneTime || 0) / max) * 100);
            const recurringPct = Math.round(((b.recurring || 0) / max) * 100);
            return {
                ...b,
                title: `${b.label}: ${fmtMoney(b.total)} (${fmtMoney(b.recurring)} recurring)`,
                totalText: b.total ? fmtMoney(b.total) : '',
                oneTimeStyle: `height:${oneTimePct}%`,
                recurringStyle: `height:${recurringPct}%`
            };
        });
    }

    get recurringShare() {
        if (!this.data || !this.data.totalGiving) {
            return '0%';
        }
        return `${Math.round((this.data.recurringGiving / this.data.totalGiving) * 100)}%`;
    }

    get shiftRows() {
        if (!this.data) {
            return [];
        }
        return this.data.upcomingShifts.map((s) => {
            const pct = s.capacity ? Math.min(100, Math.round((s.filled / s.capacity) * 100)) : 0;
            return {
                ...s,
                when: s.startTime ? dateTime.format(new Date(s.startTime)) : '',
                fillText: `${s.filled} of ${s.capacity}`,
                fillStyle: `width:${pct}%`,
                fillClass: pct >= 100 ? 'fill fill_full' : 'fill',
                openText: s.open > 0 ? `${s.open} open` : 'Full',
                openClass: s.open > 0 ? 'slds-badge slds-theme_success' : 'slds-badge',
                hasWaitlist: s.waitlisted > 0,
                waitlistText: `${s.waitlisted} waitlisted`
            };
        });
    }

    get hasShifts() {
        return this.shiftRows.length > 0;
    }

    get volunteerRows() {
        if (!this.data) {
            return [];
        }
        const top = Math.max(1, ...this.data.topVolunteers.map((v) => v.hours || 0));
        return this.data.topVolunteers.map((v) => ({
            ...v,
            hoursText: fmtHours(v.hours),
            barStyle: `width:${Math.max(4, Math.round(((v.hours || 0) / top) * 100))}%`
        }));
    }

    get hasVolunteers() {
        return this.volunteerRows.length > 0;
    }

    get donorRows() {
        if (!this.data) {
            return [];
        }
        return this.data.lapsedDonors.map((d) => ({
            ...d,
            lifetimeText: fmtMoney(d.lifetimeGiving),
            sinceText: d.daysSinceLastGift === null || d.daysSinceLastGift === undefined ? '' : `${d.daysSinceLastGift} days ago`
        }));
    }

    get hasDonors() {
        return this.donorRows.length > 0;
    }

    handleRange(event) {
        this.range = event.detail.value;
    }

    handleRefresh() {
        return refreshApex(this.wiredResult);
    }

    handleOpen(event) {
        event.preventDefault();
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: { recordId: event.currentTarget.dataset.id, actionName: 'view' }
        });
    }
}
