import { createElement } from 'lwc';
import NonprofitDashboard, { fmtHours, fmtMoney } from 'c/nonprofitDashboard';
import getDashboard from '@salesforce/apex/NonprofitDashboardController.getDashboard';

jest.mock(
    '@salesforce/apex/NonprofitDashboardController.getDashboard',
    () => {
        const { createApexTestWireAdapter } = require('@salesforce/sfdx-lwc-jest');
        return { default: createApexTestWireAdapter(jest.fn()) };
    },
    { virtual: true }
);

// Fictional sample payload.
const SAMPLE = {
    months: 12,
    volunteerHours: 42.5,
    activeVolunteers: 7,
    upcomingShiftCount: 2,
    upcomingOpenSlots: 3,
    upcomingFillRate: 70,
    totalGiving: 1200,
    recurringGiving: 300,
    donors: 9,
    retentionRate: 55.6,
    lapsedCount: 1,
    givingByMonth: [
        { key: '2026-10', label: 'Oct 26', oneTime: 400, recurring: 100, total: 500 },
        { key: '2026-11', label: 'Nov 26', oneTime: 500, recurring: 200, total: 700 }
    ],
    upcomingShifts: [
        {
            id: 'a01000000000001AAA',
            name: 'Sample Pantry Shift',
            program: 'Sample Program',
            startTime: '2026-12-01T15:00:00.000Z',
            capacity: 4,
            filled: 4,
            open: 0,
            waitlisted: 2
        },
        {
            id: 'a01000000000002AAA',
            name: 'Sample Tutoring Shift',
            program: 'Sample Program',
            startTime: '2026-12-02T15:00:00.000Z',
            capacity: 6,
            filled: 3,
            open: 3,
            waitlisted: 0
        }
    ],
    topVolunteers: [{ id: '003000000000001AAA', name: 'Sample Volunteer', hours: 12, shifts: 4 }],
    lapsedDonors: [{ id: '003000000000002AAA', name: 'Sample Donor', lifetimeGiving: 900, lastGiftDate: '2025-08-01', daysSinceLastGift: 482 }]
};

const flush = () => Promise.resolve();

describe('c-nonprofit-dashboard', () => {
    afterEach(() => {
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
    });

    it('renders KPIs, chart, shifts, volunteers and lapsed donors', async () => {
        const el = createElement('c-nonprofit-dashboard', { is: NonprofitDashboard });
        document.body.appendChild(el);
        getDashboard.emit(SAMPLE);
        await flush();

        const kpis = el.shadowRoot.querySelectorAll('.kpi_value');
        expect(kpis.length).toBe(6);
        expect(kpis[0].textContent).toBe('42.5 h');
        expect(kpis[3].textContent).toBe('$1,200');
        expect(kpis[4].textContent).toBe('55.6%');
        expect(el.shadowRoot.querySelectorAll('.col').length).toBe(2);
        expect(el.shadowRoot.querySelector('.panel_sub').textContent).toContain('25% of giving');
        const shifts = el.shadowRoot.querySelectorAll('.shift');
        expect(shifts.length).toBe(2);
        expect(shifts[0].textContent).toContain('Full');
        expect(shifts[0].textContent).toContain('2 waitlisted');
        expect(el.shadowRoot.querySelector('.fill_full')).not.toBeNull();
        expect(el.shadowRoot.querySelector('.vol_value').textContent).toBe('12 h');
        expect(el.shadowRoot.querySelector('tbody').textContent).toContain('482 days ago');
    });

    it('shows empty states and n/a retention', async () => {
        const el = createElement('c-nonprofit-dashboard', { is: NonprofitDashboard });
        document.body.appendChild(el);
        getDashboard.emit({ ...SAMPLE, retentionRate: null, totalGiving: 0, upcomingShifts: [], topVolunteers: [], lapsedDonors: [] });
        await flush();
        expect(el.shadowRoot.querySelectorAll('.kpi_value')[4].textContent).toBe('n/a');
        expect(el.shadowRoot.textContent).toContain('No shifts in the next 30 days.');
        expect(el.shadowRoot.textContent).toContain('No lapsed donors.');
    });

    it('shows an error', async () => {
        const el = createElement('c-nonprofit-dashboard', { is: NonprofitDashboard });
        document.body.appendChild(el);
        getDashboard.error({ message: 'Boom' });
        await flush();
        expect(el.shadowRoot.querySelector('.slds-text-color_error')).not.toBeNull();
    });

    it('formats helpers', () => {
        expect(fmtMoney(null)).toBe('$0');
        expect(fmtHours(1.25)).toBe('1.3 h');
    });
});
