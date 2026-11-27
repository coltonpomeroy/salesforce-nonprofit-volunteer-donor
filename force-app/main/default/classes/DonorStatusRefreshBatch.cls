/**
 * Recomputes donor rollups and status for every donor. Run nightly.
 * Built by Sooner Tech Solutions, https://soonertechsolutions.com
 */
public with sharing class DonorStatusRefreshBatch implements Database.Batchable<SObject> {
    public Database.QueryLocator start(Database.BatchableContext ctx) {
        return Database.getQueryLocator([SELECT Id FROM Contact WHERE Gift_Count__c > 0]);
    }

    public void execute(Database.BatchableContext ctx, List<Contact> scope) {
        DonorStatsService.recalc(new Map<Id, Contact>(scope).keySet(), Date.today());
    }

    public void finish(Database.BatchableContext ctx) {
    }
}
