/**
 * Creates Gift installments for Active recurring gifts that are due, then moves
 * Next Gift Date forward by the frequency. Catches up missed installments, up
 * to a cap per run.
 * Built by Sooner Tech Solutions, https://soonertechsolutions.com
 */
public with sharing class RecurringGiftService {
    public static final String ACTIVE = 'Active';
    public static final String ENDED = 'Ended';
    public static final Integer DEFAULT_MAX_PER_RUN = 24;

    public static Integer generateDue(Date asOf) {
        return generateDue(
            [
                SELECT
                    Id,
                    Donor__c,
                    Program__c,
                    Amount__c,
                    Frequency__c,
                    Status__c,
                    Start_Date__c,
                    End_Date__c,
                    Next_Gift_Date__c,
                    Installments_Created__c,
                    Payment_Method__c
                FROM Recurring_Gift__c
                WHERE Status__c = :ACTIVE AND Next_Gift_Date__c <= :asOf
                LIMIT 2000
            ],
            asOf,
            DEFAULT_MAX_PER_RUN
        );
    }

    public static Integer generateDue(List<Recurring_Gift__c> scope, Date asOf, Integer maxPerRecord) {
        List<Gift__c> gifts = new List<Gift__c>();
        List<Recurring_Gift__c> updates = new List<Recurring_Gift__c>();
        for (Recurring_Gift__c rg : scope) {
            if (rg.Status__c != ACTIVE) {
                continue;
            }
            Date next = rg.Next_Gift_Date__c == null ? rg.Start_Date__c : rg.Next_Gift_Date__c;
            if (next == null) {
                continue;
            }
            Integer created = 0;
            while (next <= asOf && created < maxPerRecord && (rg.End_Date__c == null || next <= rg.End_Date__c)) {
                gifts.add(
                    new Gift__c(
                        Donor__c = rg.Donor__c,
                        Program__c = rg.Program__c,
                        Recurring_Gift__c = rg.Id,
                        Amount__c = rg.Amount__c,
                        Gift_Date__c = next,
                        Payment_Method__c = rg.Payment_Method__c,
                        Status__c = DonorStatsService.RECEIVED
                    )
                );
                created++;
                next = advance(next, rg.Frequency__c);
            }
            Recurring_Gift__c upd = new Recurring_Gift__c(
                Id = rg.Id,
                Next_Gift_Date__c = next,
                Installments_Created__c = (rg.Installments_Created__c == null ? 0 : rg.Installments_Created__c) + created
            );
            if (rg.End_Date__c != null && next > rg.End_Date__c) {
                upd.Status__c = ENDED;
            }
            updates.add(upd);
        }
        insert gifts;
        update updates;
        return gifts.size();
    }

    public static Date advance(Date d, String frequency) {
        if (frequency == 'Quarterly') {
            return d.addMonths(3);
        }
        if (frequency == 'Annually') {
            return d.addYears(1);
        }
        return d.addMonths(1);
    }
}
