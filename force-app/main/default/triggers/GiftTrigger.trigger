trigger GiftTrigger on Gift__c(before insert, after insert, after update, after delete, after undelete) {
    if (Trigger.isBefore && Trigger.isInsert) {
        GiftThankYouService.flagEligible(Trigger.new);
    } else if (Trigger.isAfter) {
        if (Trigger.isInsert) {
            GiftThankYouService.createTasks(Trigger.new);
        }
        DonorStatsService.recalcForGifts(Trigger.isDelete ? Trigger.old : Trigger.new, Trigger.oldMap);
    }
}
