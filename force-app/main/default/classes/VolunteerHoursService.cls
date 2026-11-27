/**
 * Rolls Attended signup hours up to the volunteer (Contact).
 * Built by Sooner Tech Solutions, https://soonertechsolutions.com
 */
public with sharing class VolunteerHoursService {
    public static void recalc(Set<Id> contactIds) {
        if (contactIds == null || contactIds.isEmpty()) {
            return;
        }
        Map<Id, Contact> updates = new Map<Id, Contact>();
        for (Id contactId : contactIds) {
            updates.put(contactId, new Contact(Id = contactId, Volunteer_Hours__c = 0, Shifts_Attended__c = 0));
        }
        for (AggregateResult ar : [
            SELECT Volunteer__c contactId, SUM(Hours__c) hours, COUNT(Id) shifts
            FROM Volunteer_Signup__c
            WHERE Volunteer__c IN :contactIds AND Status__c = :ShiftSignupService.ATTENDED
            GROUP BY Volunteer__c
        ]) {
            Contact c = updates.get((Id) ar.get('contactId'));
            Decimal hours = (Decimal) ar.get('hours');
            c.Volunteer_Hours__c = hours == null ? 0 : hours;
            c.Shifts_Attended__c = (Integer) ar.get('shifts');
        }
        update updates.values();
    }
}
