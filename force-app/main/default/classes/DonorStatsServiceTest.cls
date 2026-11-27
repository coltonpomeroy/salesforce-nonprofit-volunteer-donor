@IsTest
private class DonorStatsServiceTest {
    @IsTest
    static void rollsUpGivingAndStatus() {
        List<Contact> donors = NonprofitTestFactory.contacts(3);
        Date today = Date.today();
        insert new List<Gift__c>{
            NonprofitTestFactory.gift(donors[0].Id, 100, today.addDays(-500)),
            NonprofitTestFactory.gift(donors[0].Id, 50, today.addDays(-10)),
            NonprofitTestFactory.gift(donors[1].Id, 25, today.addDays(-5)),
            NonprofitTestFactory.gift(donors[2].Id, 75, today.addDays(-400))
        };

        Map<Id, Contact> byId = new Map<Id, Contact>(
            [
                SELECT Lifetime_Giving__c, Gift_Count__c, Giving_Last_365_Days__c, Donor_Status__c, First_Gift_Date__c, Last_Gift_Date__c
                FROM Contact
                WHERE Id IN :donors
            ]
        );
        Contact active = byId.get(donors[0].Id);
        Assert.areEqual(150, active.Lifetime_Giving__c);
        Assert.areEqual(2, active.Gift_Count__c);
        Assert.areEqual(50, active.Giving_Last_365_Days__c);
        Assert.areEqual('Active', active.Donor_Status__c);
        Assert.areEqual(today.addDays(-500), active.First_Gift_Date__c);
        Assert.areEqual('New', byId.get(donors[1].Id).Donor_Status__c);
        Assert.areEqual('Lapsed', byId.get(donors[2].Id).Donor_Status__c);
    }

    @IsTest
    static void refundsAndDeletesRecalculate() {
        Contact donor = NonprofitTestFactory.contacts(1)[0];
        Gift__c g1 = NonprofitTestFactory.gift(donor.Id, 100, Date.today());
        Gift__c g2 = NonprofitTestFactory.gift(donor.Id, 40, Date.today());
        insert new List<Gift__c>{ g1, g2 };

        g1.Status__c = 'Refunded';
        update g1;
        Assert.areEqual(40, [SELECT Lifetime_Giving__c FROM Contact WHERE Id = :donor.Id].Lifetime_Giving__c);

        delete g2;
        Contact c = [
            SELECT Lifetime_Giving__c, Gift_Count__c, Donor_Status__c
            FROM Contact
            WHERE Id = :donor.Id
        ];
        Assert.areEqual(0, c.Lifetime_Giving__c);
        Assert.areEqual(0, c.Gift_Count__c);
        Assert.isNull(c.Donor_Status__c);

        undelete g2;
        Assert.areEqual(40, [SELECT Lifetime_Giving__c FROM Contact WHERE Id = :donor.Id].Lifetime_Giving__c);
    }

    @IsTest
    static void thankYouTasksOnlyForRecentGifts() {
        NonprofitSettings.testOverride = new Nonprofit_Setting__mdt(
            Lapsed_After_Days__c = 365,
            Thank_You_Due_Days__c = 3,
            Thank_You_Window_Days__c = 30,
            Major_Gift_Amount__c = 500
        );
        Contact donor = NonprofitTestFactory.contacts(1)[0];
        Gift__c recent = NonprofitTestFactory.gift(donor.Id, 50, Date.today());
        Gift__c major = NonprofitTestFactory.gift(donor.Id, 750, null);
        Gift__c old = NonprofitTestFactory.gift(donor.Id, 20, Date.today().addDays(-90));
        Gift__c anonymous = NonprofitTestFactory.gift(null, 10, Date.today());

        Test.startTest();
        insert new List<Gift__c>{ recent, major, old, anonymous };
        Test.stopTest();

        List<Task> tasks = [
            SELECT Subject, Priority, ActivityDate, WhatId
            FROM Task
            WHERE WhoId = :donor.Id
            ORDER BY Subject
        ];
        Assert.areEqual(2, tasks.size());
        Assert.isTrue(tasks[0].Subject.startsWith('Major gift thank you'));
        Assert.areEqual('High', tasks[0].Priority);
        Assert.areEqual(Date.today().addDays(3), tasks[0].ActivityDate);
        Assert.areEqual('Normal', tasks[1].Priority);
        Assert.areEqual(Date.today(), [SELECT Gift_Date__c FROM Gift__c WHERE Id = :major.Id].Gift_Date__c, 'blank date defaults to today');
        Assert.isFalse([SELECT Thank_You_Task_Created__c FROM Gift__c WHERE Id = :old.Id].Thank_You_Task_Created__c);
        Assert.areEqual('gift', GiftThankYouService.formatAmount(null));
    }

    @IsTest
    static void statusRules() {
        Date today = Date.newInstance(2026, 6, 1);
        Assert.isNull(DonorStatsService.statusFor(null, null, today, 365));
        Assert.areEqual('Lapsed', DonorStatsService.statusFor(today.addDays(-800), today.addDays(-366), today, 365));
        Assert.areEqual('New', DonorStatsService.statusFor(today.addDays(-30), today.addDays(-1), today, 365));
        Assert.areEqual('Active', DonorStatsService.statusFor(today.addDays(-800), today.addDays(-1), today, 365));
    }

    @IsTest
    static void refreshBatchRecomputes() {
        Contact donor = NonprofitTestFactory.contacts(1)[0];
        insert NonprofitTestFactory.gift(donor.Id, 60, Date.today().addDays(-2));
        update new Contact(Id = donor.Id, Donor_Status__c = 'Lapsed');
        Test.startTest();
        Database.executeBatch(new DonorStatusRefreshBatch(), 200);
        Test.stopTest();
        Assert.areEqual('New', [SELECT Donor_Status__c FROM Contact WHERE Id = :donor.Id].Donor_Status__c);
    }
}
