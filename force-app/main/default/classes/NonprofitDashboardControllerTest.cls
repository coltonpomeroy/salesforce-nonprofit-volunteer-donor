@IsTest
private class NonprofitDashboardControllerTest {
    @IsTest
    static void buildsVolunteerAndGivingStats() {
        NonprofitTestFactory.grantAppPermissions();
        Program__c p = NonprofitTestFactory.program('Test Pantry');
        Volunteer_Shift__c past = NonprofitTestFactory.shift(p.Id, 5, -3, 4);
        Volunteer_Shift__c upcoming = NonprofitTestFactory.shift(p.Id, 4, 2, 2);
        insert new List<Volunteer_Shift__c>{ past, upcoming };
        List<Contact> people = NonprofitTestFactory.contacts(3);
        insert new List<Volunteer_Signup__c>{
            new Volunteer_Signup__c(Volunteer_Shift__c = past.Id, Volunteer__c = people[0].Id, Status__c = 'Attended'),
            new Volunteer_Signup__c(Volunteer_Shift__c = past.Id, Volunteer__c = people[1].Id, Status__c = 'Attended', Hours__c = 2),
            NonprofitTestFactory.signup(upcoming.Id, people[2].Id)
        };
        Date today = Date.today();
        Recurring_Gift__c rg = new Recurring_Gift__c(
            Donor__c = people[0].Id,
            Amount__c = 20,
            Frequency__c = 'Monthly',
            Status__c = 'Active',
            Start_Date__c = today
        );
        insert rg;
        insert new List<Gift__c>{
            NonprofitTestFactory.gift(people[0].Id, 100, today),
            new Gift__c(Donor__c = people[0].Id, Amount__c = 20, Gift_Date__c = today, Recurring_Gift__c = rg.Id),
            NonprofitTestFactory.gift(people[1].Id, 300, today.addDays(-500)),
            NonprofitTestFactory.gift(people[2].Id, 50, today.addDays(-400)),
            NonprofitTestFactory.gift(people[2].Id, 70, today)
        };

        NonprofitDashboardController.Dashboard d;
        Test.startTest();
        System.runAs(new User(Id = UserInfo.getUserId())) {
            d = NonprofitDashboardController.getDashboard(12);
        }
        Test.stopTest();

        Assert.areEqual(12, d.months);
        Assert.areEqual(6, d.volunteerHours, '4 default plus 2 entered');
        Assert.areEqual(2, d.activeVolunteers);
        Assert.areEqual(people[0].Id, d.topVolunteers[0].id, 'most hours first');
        Assert.areEqual(1, d.upcomingShiftCount);
        Assert.areEqual(3, d.upcomingOpenSlots);
        Assert.areEqual(25.0, d.upcomingFillRate);
        Assert.areEqual(12, d.givingByMonth.size());
        Assert.areEqual(190, d.totalGiving);
        Assert.areEqual(20, d.recurringGiving);
        Assert.areEqual(190, d.givingByMonth[11].total);
        Assert.areEqual(2, d.donors);
        Assert.areEqual(50.0, d.retentionRate, 'two prior donors, one gave again');
        Assert.areEqual(1, d.lapsedCount);
        Assert.areEqual(people[1].Id, d.lapsedDonors[0].id);
        Assert.areEqual(500, d.lapsedDonors[0].daysSinceLastGift);
    }

    @IsTest
    static void emptyOrgDefaults() {
        NonprofitTestFactory.grantAppPermissions();
        NonprofitDashboardController.Dashboard d;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            d = NonprofitDashboardController.getDashboard(null);
        }
        Assert.areEqual(12, d.months);
        Assert.areEqual(0, d.totalGiving);
        Assert.isNull(d.retentionRate);
        Assert.areEqual(0, d.upcomingFillRate);
    }
}
