@IsTest
private class RecurringGiftServiceTest {
    @IsTest
    static void catchesUpMonthlyInstallments() {
        Contact donor = NonprofitTestFactory.contacts(1)[0];
        Date start = Date.today().addMonths(-3);
        Recurring_Gift__c rg = new Recurring_Gift__c(
            Donor__c = donor.Id,
            Amount__c = 25,
            Frequency__c = 'Monthly',
            Status__c = 'Active',
            Start_Date__c = start,
            Next_Gift_Date__c = start
        );
        insert rg;

        Integer created = RecurringGiftService.generateDue(Date.today());

        Assert.areEqual(4, created, 'three months back plus this month');
        rg = [
            SELECT Next_Gift_Date__c, Installments_Created__c
            FROM Recurring_Gift__c
            WHERE Id = :rg.Id
        ];
        Assert.areEqual(start.addMonths(4), rg.Next_Gift_Date__c);
        Assert.areEqual(4, rg.Installments_Created__c);
        Assert.areEqual(100, [SELECT Lifetime_Giving__c FROM Contact WHERE Id = :donor.Id].Lifetime_Giving__c);
        Assert.areEqual(4, [SELECT COUNT() FROM Gift__c WHERE Recurring_Gift__c = :rg.Id]);
    }

    @IsTest
    static void endsAtEndDateAndSkipsInactive() {
        Contact donor = NonprofitTestFactory.contacts(1)[0];
        Date start = Date.today().addMonths(-12);
        Recurring_Gift__c quarterly = new Recurring_Gift__c(
            Donor__c = donor.Id,
            Amount__c = 100,
            Frequency__c = 'Quarterly',
            Status__c = 'Active',
            Start_Date__c = start,
            End_Date__c = start.addMonths(4)
        );
        Recurring_Gift__c paused = new Recurring_Gift__c(
            Donor__c = donor.Id,
            Amount__c = 10,
            Frequency__c = 'Annually',
            Status__c = 'Paused',
            Start_Date__c = start,
            Next_Gift_Date__c = start
        );
        Recurring_Gift__c noDate = new Recurring_Gift__c(Donor__c = donor.Id, Amount__c = 10, Frequency__c = 'Annually', Status__c = 'Active');
        insert new List<Recurring_Gift__c>{ quarterly, paused, noDate };

        Integer created = RecurringGiftService.generateDue(new List<Recurring_Gift__c>{ quarterly, paused, noDate }, Date.today(), 24);

        Assert.areEqual(2, created, 'start and start plus 3 months, then the end date stops it');
        Assert.areEqual('Ended', [SELECT Status__c FROM Recurring_Gift__c WHERE Id = :quarterly.Id].Status__c);
        Assert.areEqual(Date.newInstance(2027, 1, 31), RecurringGiftService.advance(Date.newInstance(2026, 1, 31), 'Annually'));
    }

    @IsTest
    static void nightlyJobRunsAndSchedules() {
        Contact donor = NonprofitTestFactory.contacts(1)[0];
        insert new Recurring_Gift__c(
            Donor__c = donor.Id,
            Amount__c = 15,
            Frequency__c = 'Monthly',
            Status__c = 'Active',
            Start_Date__c = Date.today(),
            Next_Gift_Date__c = Date.today()
        );
        NonprofitNightlyJob.jobName = 'Nonprofit Hub unit test';
        Test.startTest();
        Id jobId = NonprofitNightlyJob.scheduleNightly();
        new NonprofitNightlyJob().execute((SchedulableContext) null);
        Test.stopTest();
        Assert.isNotNull(jobId);
        Assert.areEqual(1, [SELECT COUNT() FROM Gift__c WHERE Donor__c = :donor.Id]);
    }
}
