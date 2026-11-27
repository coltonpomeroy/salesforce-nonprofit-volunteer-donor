@IsTest
private class ShiftSignupServiceTest {
    @IsTest
    static void fillsToCapacityThenWaitlistsInOrder() {
        Program__c p = NonprofitTestFactory.program('Test Pantry');
        Volunteer_Shift__c s = NonprofitTestFactory.shift(p.Id, 2, 3, 3);
        insert s;
        List<Contact> people = NonprofitTestFactory.contacts(4);
        List<Volunteer_Signup__c> rows = new List<Volunteer_Signup__c>();
        for (Contact c : people) {
            rows.add(NonprofitTestFactory.signup(s.Id, c.Id));
        }

        Test.startTest();
        insert rows;
        Test.stopTest();

        List<Volunteer_Signup__c> saved = [
            SELECT Status__c, Waitlist_Position__c
            FROM Volunteer_Signup__c
            WHERE Id IN :rows
            ORDER BY Name
        ];
        Assert.areEqual('Confirmed', saved[0].Status__c);
        Assert.areEqual('Confirmed', saved[1].Status__c);
        Assert.areEqual('Waitlisted', saved[2].Status__c);
        Assert.areEqual(1, saved[2].Waitlist_Position__c);
        Assert.areEqual(2, saved[3].Waitlist_Position__c);
        s = [
            SELECT Filled__c, Waitlisted__c, Open_Slots__c
            FROM Volunteer_Shift__c
            WHERE Id = :s.Id
        ];
        Assert.areEqual(2, s.Filled__c);
        Assert.areEqual(2, s.Waitlisted__c);
        Assert.areEqual(0, s.Open_Slots__c);
    }

    @IsTest
    static void cancellationPromotesFirstOnWaitlist() {
        Program__c p = NonprofitTestFactory.program('Test Pantry');
        Volunteer_Shift__c s = NonprofitTestFactory.shift(p.Id, 1, 3, 3);
        insert s;
        List<Contact> people = NonprofitTestFactory.contacts(3);
        Volunteer_Signup__c first = NonprofitTestFactory.signup(s.Id, people[0].Id);
        insert first;
        Volunteer_Signup__c second = NonprofitTestFactory.signup(s.Id, people[1].Id);
        insert second;
        Volunteer_Signup__c third = NonprofitTestFactory.signup(s.Id, people[2].Id);
        insert third;

        Test.startTest();
        first.Status__c = 'Cancelled';
        update first;
        Test.stopTest();

        second = [
            SELECT Status__c, Waitlist_Position__c, Promoted_From_Waitlist__c
            FROM Volunteer_Signup__c
            WHERE Id = :second.Id
        ];
        Assert.areEqual('Confirmed', second.Status__c);
        Assert.isTrue(second.Promoted_From_Waitlist__c);
        Assert.isNull(second.Waitlist_Position__c);
        Assert.areEqual('Waitlisted', [SELECT Status__c FROM Volunteer_Signup__c WHERE Id = :third.Id].Status__c);
        s = [
            SELECT Filled__c, Waitlisted__c
            FROM Volunteer_Shift__c
            WHERE Id = :s.Id
        ];
        Assert.areEqual(1, s.Filled__c);
        Assert.areEqual(1, s.Waitlisted__c);
    }

    @IsTest
    static void deleteAndCapacityIncreasePromote() {
        Program__c p = NonprofitTestFactory.program('Test Pantry');
        Volunteer_Shift__c s = NonprofitTestFactory.shift(p.Id, 1, 3, 3);
        insert s;
        List<Contact> people = NonprofitTestFactory.contacts(3);
        List<Volunteer_Signup__c> rows = new List<Volunteer_Signup__c>{
            NonprofitTestFactory.signup(s.Id, people[0].Id),
            NonprofitTestFactory.signup(s.Id, people[1].Id),
            NonprofitTestFactory.signup(s.Id, people[2].Id)
        };
        insert rows;

        delete rows[0];
        Assert.areEqual('Confirmed', [SELECT Status__c FROM Volunteer_Signup__c WHERE Id = :rows[1].Id].Status__c);

        s.Capacity__c = 5;
        update s;
        Assert.areEqual('Confirmed', [SELECT Status__c FROM Volunteer_Signup__c WHERE Id = :rows[2].Id].Status__c);
        Assert.areEqual(2, [SELECT Filled__c FROM Volunteer_Shift__c WHERE Id = :s.Id].Filled__c);

        undelete rows[0];
        Assert.areEqual(3, [SELECT Filled__c FROM Volunteer_Shift__c WHERE Id = :s.Id].Filled__c);
    }

    @IsTest
    static void attendedRollsUpHoursAndReconfirmRespectsCapacity() {
        Program__c p = NonprofitTestFactory.program('Test Tutoring');
        Volunteer_Shift__c past = NonprofitTestFactory.shift(p.Id, 1, -2, 3);
        Volunteer_Shift__c other = NonprofitTestFactory.shift(p.Id, 1, -1, 2);
        insert new List<Volunteer_Shift__c>{ past, other };
        List<Contact> people = NonprofitTestFactory.contacts(2);
        Volunteer_Signup__c a = NonprofitTestFactory.signup(past.Id, people[0].Id);
        Volunteer_Signup__c b = NonprofitTestFactory.signup(other.Id, people[0].Id);
        Volunteer_Signup__c c = new Volunteer_Signup__c(Volunteer_Shift__c = past.Id, Volunteer__c = people[1].Id, Status__c = 'Cancelled');
        insert new List<Volunteer_Signup__c>{ a, b, c };

        a.Status__c = 'Attended';
        b.Status__c = 'Attended';
        b.Hours__c = 1.5;
        update new List<Volunteer_Signup__c>{ a, b };

        Contact v = [
            SELECT Volunteer_Hours__c, Shifts_Attended__c
            FROM Contact
            WHERE Id = :people[0].Id
        ];
        Assert.areEqual(4.5, v.Volunteer_Hours__c, '3 default hours plus 1.5 entered');
        Assert.areEqual(2, v.Shifts_Attended__c);
        Assert.areEqual(3, [SELECT Hours__c FROM Volunteer_Signup__c WHERE Id = :a.Id].Hours__c);

        // Re-confirming a cancelled signup on a full shift puts it on the waitlist.
        c.Status__c = 'Confirmed';
        update c;
        c = [
            SELECT Status__c, Waitlist_Position__c
            FROM Volunteer_Signup__c
            WHERE Id = :c.Id
        ];
        Assert.areEqual('Waitlisted', c.Status__c);
        Assert.areEqual(1, c.Waitlist_Position__c);

        // Moving it to another full shift keeps it waitlisted with a fresh position there.
        c.Status__c = 'Waitlisted';
        c.Volunteer_Shift__c = other.Id;
        update c;
        Assert.areEqual(1, [SELECT Waitlist_Position__c FROM Volunteer_Signup__c WHERE Id = :c.Id].Waitlist_Position__c);
    }

    @IsTest
    static void bulkSignupsRespectCapacity() {
        Program__c p = NonprofitTestFactory.program('Test Bulk');
        Volunteer_Shift__c s = NonprofitTestFactory.shift(p.Id, 50, 5, 2);
        Volunteer_Shift__c unlimited = NonprofitTestFactory.shift(p.Id, null, 5, 2);
        insert new List<Volunteer_Shift__c>{ s, unlimited };
        List<Contact> people = NonprofitTestFactory.contacts(200);
        List<Volunteer_Signup__c> rows = new List<Volunteer_Signup__c>();
        for (Integer i = 0; i < 200; i++) {
            rows.add(NonprofitTestFactory.signup(i < 150 ? s.Id : unlimited.Id, people[i].Id));
        }
        Test.startTest();
        insert rows;
        Test.stopTest();
        s = [
            SELECT Filled__c, Waitlisted__c
            FROM Volunteer_Shift__c
            WHERE Id = :s.Id
        ];
        Assert.areEqual(50, s.Filled__c);
        Assert.areEqual(100, s.Waitlisted__c);
        Assert.areEqual(50, [SELECT Filled__c FROM Volunteer_Shift__c WHERE Id = :unlimited.Id].Filled__c);
    }
}
