/**
 * Creates a thank you task for each recent Received gift. Major gifts get high
 * priority. The task points staff to the "Gift Thank You" email template, so a
 * person always sends the note. Nothing is emailed automatically.
 * Built by Sooner Tech Solutions, https://soonertechsolutions.com
 */
public with sharing class GiftThankYouService {
    public static final String TEMPLATE_NAME = 'Gift Thank You';

    public static void flagEligible(List<Gift__c> gifts) {
        Date earliest = Date.today().addDays(-NonprofitSettings.thankYouWindowDays());
        for (Gift__c g : gifts) {
            if (g.Status__c == null) {
                g.Status__c = DonorStatsService.RECEIVED;
            }
            if (g.Gift_Date__c == null) {
                g.Gift_Date__c = Date.today();
            }
            g.Thank_You_Task_Created__c = g.Donor__c != null && g.Status__c == DonorStatsService.RECEIVED && g.Gift_Date__c >= earliest;
        }
    }

    public static void createTasks(List<Gift__c> gifts) {
        Decimal major = NonprofitSettings.majorGiftAmount();
        Date due = Date.today().addDays(NonprofitSettings.thankYouDueDays());
        List<Task> tasks = new List<Task>();
        for (Gift__c g : gifts) {
            if (!g.Thank_You_Task_Created__c) {
                continue;
            }
            Boolean isMajor = g.Amount__c != null && g.Amount__c >= major;
            tasks.add(
                new Task(
                    WhoId = g.Donor__c,
                    WhatId = g.Id,
                    OwnerId = g.OwnerId,
                    Subject = (isMajor ? 'Major gift thank you: ' : 'Thank you: ') + formatAmount(g.Amount__c),
                    Description = 'Send a personal thank you using the "' + TEMPLATE_NAME + '" email template.',
                    Priority = isMajor ? 'High' : 'Normal',
                    Status = 'Not Started',
                    ActivityDate = due
                )
            );
        }
        if (!tasks.isEmpty()) {
            insert tasks;
        }
    }

    @TestVisible
    private static String formatAmount(Decimal amount) {
        if (amount == null) {
            return 'gift';
        }
        return '$' + amount.setScale(2).format();
    }
}
