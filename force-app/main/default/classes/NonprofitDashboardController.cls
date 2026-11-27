/**
 * Data for the nonprofitDashboard LWC: volunteer hours, upcoming shifts filled
 * vs open, giving by month (one time vs recurring), donor retention, and the
 * lapsed donors worth a call.
 * Built by Sooner Tech Solutions, https://soonertechsolutions.com
 */
public with sharing class NonprofitDashboardController {
    public class Dashboard {
        @AuraEnabled
        public Integer months;
        @AuraEnabled
        public Decimal volunteerHours = 0;
        @AuraEnabled
        public Integer activeVolunteers = 0;
        @AuraEnabled
        public Integer upcomingShiftCount = 0;
        @AuraEnabled
        public Integer upcomingOpenSlots = 0;
        @AuraEnabled
        public Decimal upcomingFillRate = 0;
        @AuraEnabled
        public Decimal totalGiving = 0;
        @AuraEnabled
        public Decimal recurringGiving = 0;
        @AuraEnabled
        public Integer donors = 0;
        @AuraEnabled
        public Decimal retentionRate;
        @AuraEnabled
        public Integer lapsedCount = 0;
        @AuraEnabled
        public List<MonthBucket> givingByMonth = new List<MonthBucket>();
        @AuraEnabled
        public List<ShiftRow> upcomingShifts = new List<ShiftRow>();
        @AuraEnabled
        public List<VolunteerRow> topVolunteers = new List<VolunteerRow>();
        @AuraEnabled
        public List<DonorRow> lapsedDonors = new List<DonorRow>();
    }

    public class MonthBucket {
        @AuraEnabled
        public String key;
        @AuraEnabled
        public String label;
        @AuraEnabled
        public Decimal oneTime = 0;
        @AuraEnabled
        public Decimal recurring = 0;
        @AuraEnabled
        public Decimal total = 0;
    }

    public class ShiftRow {
        @AuraEnabled
        public Id id;
        @AuraEnabled
        public String name;
        @AuraEnabled
        public String program;
        @AuraEnabled
        public Datetime startTime;
        @AuraEnabled
        public Integer capacity;
        @AuraEnabled
        public Integer filled;
        @AuraEnabled
        public Integer open;
        @AuraEnabled
        public Integer waitlisted;
    }

    public class VolunteerRow {
        @AuraEnabled
        public Id id;
        @AuraEnabled
        public String name;
        @AuraEnabled
        public Decimal hours;
        @AuraEnabled
        public Integer shifts;
    }

    public class DonorRow {
        @AuraEnabled
        public Id id;
        @AuraEnabled
        public String name;
        @AuraEnabled
        public Decimal lifetimeGiving;
        @AuraEnabled
        public Date lastGiftDate;
        @AuraEnabled
        public Integer daysSinceLastGift;
    }

    @AuraEnabled(cacheable=true)
    public static Dashboard getDashboard(Integer months) {
        Integer window = months == null || months <= 0 ? 12 : Math.min(months, 36);
        Date today = Date.today();
        Date sinceDate = today.toStartOfMonth().addMonths(-(window - 1));
        Datetime sinceTime = Datetime.newInstance(sinceDate, Time.newInstance(0, 0, 0, 0));
        Datetime now = Datetime.now();
        Datetime horizon = now.addDays(30);

        Dashboard d = new Dashboard();
        d.months = window;
        loadVolunteering(d, sinceTime, now, horizon);
        loadGiving(d, sinceDate, today, window);
        return d;
    }

    private static void loadVolunteering(Dashboard d, Datetime sinceTime, Datetime now, Datetime horizon) {
        Map<Id, VolunteerRow> rows = new Map<Id, VolunteerRow>();
        for (AggregateResult ar : [
            SELECT Volunteer__c contactId, SUM(Hours__c) hours, COUNT(Id) shifts
            FROM Volunteer_Signup__c
            WHERE Status__c = 'Attended' AND Volunteer__c != NULL AND Volunteer_Shift__r.Start__c >= :sinceTime AND Volunteer_Shift__r.Start__c <= :now
            WITH USER_MODE
            GROUP BY Volunteer__c
        ]) {
            VolunteerRow r = new VolunteerRow();
            r.id = (Id) ar.get('contactId');
            Decimal hours = (Decimal) ar.get('hours');
            r.hours = hours == null ? 0 : hours;
            r.shifts = (Integer) ar.get('shifts');
            rows.put(r.id, r);
            d.volunteerHours += r.hours;
        }
        d.activeVolunteers = rows.size();
        for (Contact c : [
            SELECT Id, Name
            FROM Contact
            WHERE Id IN :rows.keySet()
            WITH USER_MODE
        ]) {
            rows.get(c.Id).name = c.Name;
        }
        List<VolunteerRowSort> sorted = new List<VolunteerRowSort>();
        for (VolunteerRow r : rows.values()) {
            sorted.add(new VolunteerRowSort(r));
        }
        sorted.sort();
        for (Integer i = 0; i < sorted.size() && i < 5; i++) {
            d.topVolunteers.add(sorted[i].row);
        }

        Integer capacityTotal = 0;
        Integer filledTotal = 0;
        for (Volunteer_Shift__c s : [
            SELECT Id, Name, Program__r.Name, Start__c, Capacity__c, Filled__c, Open_Slots__c, Waitlisted__c
            FROM Volunteer_Shift__c
            WHERE Start__c >= :now AND Start__c <= :horizon
            WITH USER_MODE
            ORDER BY Start__c ASC
            LIMIT 200
        ]) {
            d.upcomingShiftCount++;
            Integer capacity = s.Capacity__c == null ? 0 : s.Capacity__c.intValue();
            Integer filled = s.Filled__c == null ? 0 : s.Filled__c.intValue();
            capacityTotal += capacity;
            filledTotal += Math.min(filled, capacity);
            d.upcomingOpenSlots += s.Open_Slots__c == null ? 0 : s.Open_Slots__c.intValue();
            if (d.upcomingShifts.size() < 8) {
                ShiftRow r = new ShiftRow();
                r.id = s.Id;
                r.name = s.Name;
                r.program = s.Program__r == null ? null : s.Program__r.Name;
                r.startTime = s.Start__c;
                r.capacity = capacity;
                r.filled = filled;
                r.open = s.Open_Slots__c == null ? 0 : s.Open_Slots__c.intValue();
                r.waitlisted = s.Waitlisted__c == null ? 0 : s.Waitlisted__c.intValue();
                d.upcomingShifts.add(r);
            }
        }
        d.upcomingFillRate = capacityTotal == 0 ? 0 : (100.0 * filledTotal / capacityTotal).setScale(1);
    }

    private static void loadGiving(Dashboard d, Date sinceDate, Date today, Integer window) {
        Map<String, MonthBucket> buckets = new Map<String, MonthBucket>();
        for (Integer i = 0; i < window; i++) {
            Date m = sinceDate.addMonths(i);
            MonthBucket b = new MonthBucket();
            b.key = m.year() + '-' + String.valueOf(m.month()).leftPad(2, '0');
            b.label = Datetime.newInstance(m.year(), m.month(), 1).format('MMM yy');
            buckets.put(b.key, b);
            d.givingByMonth.add(b);
        }
        for (AggregateResult ar : [
            SELECT CALENDAR_YEAR(Gift_Date__c) y, CALENDAR_MONTH(Gift_Date__c) m, SUM(Amount__c) total
            FROM Gift__c
            WHERE Status__c = 'Received' AND Gift_Date__c >= :sinceDate AND Gift_Date__c <= :today AND Recurring_Gift__c = NULL
            WITH USER_MODE
            GROUP BY CALENDAR_YEAR(Gift_Date__c), CALENDAR_MONTH(Gift_Date__c)
        ]) {
            MonthBucket b = buckets.get(key(ar));
            if (b != null) {
                b.oneTime = amount(ar);
            }
        }
        for (AggregateResult ar : [
            SELECT CALENDAR_YEAR(Gift_Date__c) y, CALENDAR_MONTH(Gift_Date__c) m, SUM(Amount__c) total
            FROM Gift__c
            WHERE Status__c = 'Received' AND Gift_Date__c >= :sinceDate AND Gift_Date__c <= :today AND Recurring_Gift__c != NULL
            WITH USER_MODE
            GROUP BY CALENDAR_YEAR(Gift_Date__c), CALENDAR_MONTH(Gift_Date__c)
        ]) {
            MonthBucket b = buckets.get(key(ar));
            if (b != null) {
                b.recurring = amount(ar);
            }
        }
        for (MonthBucket b : d.givingByMonth) {
            b.total = b.oneTime + b.recurring;
            d.totalGiving += b.total;
            d.recurringGiving += b.recurring;
        }

        // Retention: donors from the 12 months before the last 12 who gave again in the last 12.
        Date currentStart = today.addDays(-365);
        Date priorStart = today.addDays(-730);
        Set<Id> current = donorSet(currentStart, today);
        Set<Id> prior = donorSet(priorStart, currentStart);
        Set<Id> windowDonors = donorSet(sinceDate, today);
        d.donors = windowDonors.size();
        if (!prior.isEmpty()) {
            Integer retained = 0;
            for (Id donorId : prior) {
                if (current.contains(donorId)) {
                    retained++;
                }
            }
            d.retentionRate = (100.0 * retained / prior.size()).setScale(1);
        }

        d.lapsedCount = [
            SELECT COUNT()
            FROM Contact
            WHERE Donor_Status__c = :DonorStatsService.STATUS_LAPSED
            WITH USER_MODE
        ];
        for (Contact c : [
            SELECT Id, Name, Lifetime_Giving__c, Last_Gift_Date__c
            FROM Contact
            WHERE Donor_Status__c = :DonorStatsService.STATUS_LAPSED
            WITH USER_MODE
            ORDER BY Lifetime_Giving__c DESC NULLS LAST
            LIMIT 8
        ]) {
            DonorRow r = new DonorRow();
            r.id = c.Id;
            r.name = c.Name;
            r.lifetimeGiving = c.Lifetime_Giving__c;
            r.lastGiftDate = c.Last_Gift_Date__c;
            r.daysSinceLastGift = c.Last_Gift_Date__c == null ? null : c.Last_Gift_Date__c.daysBetween(today);
            d.lapsedDonors.add(r);
        }
    }

    private static Set<Id> donorSet(Date fromDate, Date toDate) {
        Set<Id> ids = new Set<Id>();
        for (AggregateResult ar : [
            SELECT Donor__c donorId
            FROM Gift__c
            WHERE Status__c = 'Received' AND Donor__c != NULL AND Gift_Date__c > :fromDate AND Gift_Date__c <= :toDate
            WITH USER_MODE
            GROUP BY Donor__c
        ]) {
            ids.add((Id) ar.get('donorId'));
        }
        return ids;
    }

    private static String key(AggregateResult ar) {
        return ar.get('y') + '-' + String.valueOf((Integer) ar.get('m')).leftPad(2, '0');
    }

    private static Decimal amount(AggregateResult ar) {
        Decimal total = (Decimal) ar.get('total');
        return total == null ? 0 : total;
    }

    private class VolunteerRowSort implements Comparable {
        VolunteerRow row;
        public VolunteerRowSort(VolunteerRow row) {
            this.row = row;
        }
        public Integer compareTo(Object other) {
            VolunteerRow o = ((VolunteerRowSort) other).row;
            if (row.hours == o.hours) {
                return (row.name == null ? '' : row.name).compareTo(o.name == null ? '' : o.name);
            }
            return row.hours > o.hours ? -1 : 1;
        }
    }
}
