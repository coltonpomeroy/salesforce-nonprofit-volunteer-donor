/**
 * Donor rollups on Contact: lifetime giving, gift count, first and last gift,
 * giving in the last 365 days, and a New / Active / Lapsed status.
 * Built by Sooner Tech Solutions, https://soonertechsolutions.com
 */
public with sharing class DonorStatsService {
    public static final String RECEIVED = 'Received';
    public static final String STATUS_NEW = 'New';
    public static final String STATUS_ACTIVE = 'Active';
    public static final String STATUS_LAPSED = 'Lapsed';

    public static void recalcForGifts(List<Gift__c> gifts, Map<Id, SObject> oldMap) {
        Set<Id> contactIds = new Set<Id>();
        for (Gift__c g : gifts) {
            contactIds.add(g.Donor__c);
            if (oldMap != null && oldMap.containsKey(g.Id)) {
                contactIds.add(((Gift__c) oldMap.get(g.Id)).Donor__c);
            }
        }
        contactIds.remove(null);
        recalc(contactIds, Date.today());
    }

    public static void recalc(Set<Id> contactIds, Date today) {
        if (contactIds == null || contactIds.isEmpty()) {
            return;
        }
        Date yearAgo = today.addDays(-365);
        Map<Id, Contact> updates = new Map<Id, Contact>();
        for (Id contactId : contactIds) {
            updates.put(
                contactId,
                new Contact(
                    Id = contactId,
                    Lifetime_Giving__c = 0,
                    Giving_Last_365_Days__c = 0,
                    Gift_Count__c = 0,
                    First_Gift_Date__c = null,
                    Last_Gift_Date__c = null,
                    Donor_Status__c = null
                )
            );
        }
        for (AggregateResult ar : [
            SELECT Donor__c contactId, SUM(Amount__c) total, COUNT(Id) gifts, MIN(Gift_Date__c) firstGift, MAX(Gift_Date__c) lastGift
            FROM Gift__c
            WHERE Donor__c IN :contactIds AND Status__c = :RECEIVED
            GROUP BY Donor__c
        ]) {
            Contact c = updates.get((Id) ar.get('contactId'));
            Decimal total = (Decimal) ar.get('total');
            c.Lifetime_Giving__c = total == null ? 0 : total;
            c.Gift_Count__c = (Integer) ar.get('gifts');
            c.First_Gift_Date__c = (Date) ar.get('firstGift');
            c.Last_Gift_Date__c = (Date) ar.get('lastGift');
            c.Donor_Status__c = statusFor(c.First_Gift_Date__c, c.Last_Gift_Date__c, today, NonprofitSettings.lapsedAfterDays());
        }
        for (AggregateResult ar : [
            SELECT Donor__c contactId, SUM(Amount__c) total
            FROM Gift__c
            WHERE Donor__c IN :contactIds AND Status__c = :RECEIVED AND Gift_Date__c > :yearAgo AND Gift_Date__c <= :today
            GROUP BY Donor__c
        ]) {
            Decimal total = (Decimal) ar.get('total');
            updates.get((Id) ar.get('contactId')).Giving_Last_365_Days__c = total == null ? 0 : total;
        }
        update updates.values();
    }

    /** New: first gift inside the window. Active: gave before and inside it. Lapsed: nothing inside it. */
    public static String statusFor(Date firstGift, Date lastGift, Date today, Integer lapsedAfterDays) {
        if (lastGift == null) {
            return null;
        }
        Date windowStart = today.addDays(-lapsedAfterDays);
        if (lastGift < windowStart) {
            return STATUS_LAPSED;
        }
        if (firstGift != null && firstGift >= windowStart) {
            return STATUS_NEW;
        }
        return STATUS_ACTIVE;
    }
}
