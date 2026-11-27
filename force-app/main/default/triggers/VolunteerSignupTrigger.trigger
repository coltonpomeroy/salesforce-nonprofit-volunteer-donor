trigger VolunteerSignupTrigger on Volunteer_Signup__c(before insert, before update, after insert, after update, after delete, after undelete) {
    if (Trigger.isBefore && Trigger.isInsert) {
        ShiftSignupService.beforeInsert(Trigger.new);
    } else if (Trigger.isBefore && Trigger.isUpdate) {
        ShiftSignupService.beforeUpdate(Trigger.new, Trigger.oldMap);
    } else if (Trigger.isAfter) {
        ShiftSignupService.afterChange(Trigger.isDelete ? Trigger.old : Trigger.new, Trigger.oldMap);
    }
}
