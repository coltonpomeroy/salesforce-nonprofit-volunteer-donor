/**
 * Nightly job: creates due recurring gift installments, then refreshes donor
 * status so donors move to Lapsed as time passes.
 * Schedule with NonprofitNightlyJob.scheduleNightly().
 * Built by Sooner Tech Solutions, https://soonertechsolutions.com
 */
public with sharing class NonprofitNightlyJob implements Schedulable, Database.Batchable<SObject> {
    public static final String JOB_NAME = 'Nonprofit Hub nightly';
    @TestVisible
    private static String jobName = JOB_NAME;

    public void execute(SchedulableContext ctx) {
        Database.executeBatch(new NonprofitNightlyJob(), 100);
    }

    public Database.QueryLocator start(Database.BatchableContext ctx) {
        Date today = Date.today();
        return Database.getQueryLocator(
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
                WHERE Status__c = :RecurringGiftService.ACTIVE AND Next_Gift_Date__c <= :today
            ]
        );
    }

    public void execute(Database.BatchableContext ctx, List<Recurring_Gift__c> scope) {
        RecurringGiftService.generateDue(scope, Date.today(), RecurringGiftService.DEFAULT_MAX_PER_RUN);
    }

    public void finish(Database.BatchableContext ctx) {
        if (!Test.isRunningTest()) {
            Database.executeBatch(new DonorStatusRefreshBatch(), 200);
        }
    }

    public static Id scheduleNightly() {
        return System.schedule(jobName, '0 0 2 * * ?', new NonprofitNightlyJob());
    }
}
