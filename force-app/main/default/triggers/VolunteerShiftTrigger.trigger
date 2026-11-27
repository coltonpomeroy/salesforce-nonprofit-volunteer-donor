trigger VolunteerShiftTrigger on Volunteer_Shift__c(after update) {
    Set<Id> grown = new Set<Id>();
    for (Volunteer_Shift__c s : Trigger.new) {
        Volunteer_Shift__c old = Trigger.oldMap.get(s.Id);
        if (s.Capacity__c != old.Capacity__c && (s.Capacity__c == null || old.Capacity__c == null || s.Capacity__c > old.Capacity__c)) {
            grown.add(s.Id);
        }
    }
    if (!grown.isEmpty()) {
        ShiftSignupService.promoteWaitlist(grown);
    }
}
