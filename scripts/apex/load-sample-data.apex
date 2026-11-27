// FICTIONAL SAMPLE DATA. Every program, supporter, shift, and gift below is made up
// for the demo. No real people, clients, donors, or results. Run:
//   sf apex run --file scripts/apex/load-sample-data.apex --target-org nonprofit-hub
// Safe to re-run: it removes earlier sample records first.

String accountName = 'Fictional Sample Data (Nonprofit demo)';
List<Account> oldAccounts = [SELECT Id FROM Account WHERE Name = :accountName];
Set<Id> oldContactIds = new Map<Id, Contact>([SELECT Id FROM Contact WHERE AccountId IN :oldAccounts]).keySet();
delete [SELECT Id FROM Gift__c WHERE Donor__c IN :oldContactIds];
delete [SELECT Id FROM Recurring_Gift__c WHERE Donor__c IN :oldContactIds];
delete [SELECT Id FROM Volunteer_Signup__c WHERE Volunteer_Shift__r.Program__r.Name LIKE 'Sample Program:%'];
delete [SELECT Id FROM Volunteer_Shift__c WHERE Program__r.Name LIKE 'Sample Program:%'];
delete [SELECT Id FROM Program__c WHERE Name LIKE 'Sample Program:%'];
delete [SELECT Id FROM Contact WHERE Id IN :oldContactIds];
delete oldAccounts;

Account org = new Account(Name = accountName, Description = 'Fictional sample data for the Nonprofit Hub demo.');
insert org;

Program__c pantry = new Program__c(Name = 'Sample Program: Community Food Pantry', Program_Type__c = 'Both', Active__c = true, Summary__c = 'Fictional program for the demo.');
Program__c reading = new Program__c(Name = 'Sample Program: Youth Reading Buddies', Program_Type__c = 'Volunteer', Active__c = true, Summary__c = 'Fictional program for the demo.');
Program__c fund = new Program__c(Name = 'Sample Program: Annual Fund', Program_Type__c = 'Fundraising', Active__c = true, Summary__c = 'Fictional program for the demo.');
insert new List<Program__c>{ pantry, reading, fund };

List<String> firstNames = new List<String>{ 'Avery', 'Blake', 'Casey', 'Devon', 'Emery', 'Finley', 'Gray', 'Harper', 'Indy', 'Jordan', 'Kai', 'Logan', 'Morgan', 'Noel', 'Oakley', 'Parker', 'Quinn', 'Reese', 'Sage', 'Taylor', 'Umi', 'Vale', 'Wren', 'Yael' };
List<Contact> people = new List<Contact>();
for (Integer i = 0; i < firstNames.size(); i++) {
    people.add(new Contact(
        AccountId = org.Id,
        FirstName = firstNames[i],
        LastName = 'Sample ' + String.valueOf(i + 1).leftPad(2, '0'),
        Email = 'sample.supporter' + (i + 1) + '@example.com',
        Description = 'Fictional sample data for the Nonprofit Hub demo.'
    ));
}
insert people;

// Shifts: two a week, eight weeks back and three weeks ahead.
Date monday = Date.today().toStartOfWeek();
List<Volunteer_Shift__c> shifts = new List<Volunteer_Shift__c>();
for (Integer week = -8; week <= 3; week++) {
    Date sat = monday.addDays(week * 7 + 5);
    Date wed = monday.addDays(week * 7 + 2);
    Datetime satStart = Datetime.newInstance(sat, Time.newInstance(9, 0, 0, 0));
    Datetime wedStart = Datetime.newInstance(wed, Time.newInstance(16, 0, 0, 0));
    shifts.add(new Volunteer_Shift__c(Name = 'Pantry Sorting ' + satStart.format('MMM d'), Program__c = pantry.Id, Start__c = satStart, End__c = satStart.addHours(3), Capacity__c = 6, Location__c = 'Sample warehouse (fictional)'));
    shifts.add(new Volunteer_Shift__c(Name = 'Reading Buddies ' + wedStart.format('MMM d'), Program__c = reading.Id, Start__c = wedStart, End__c = wedStart.addHours(2), Capacity__c = 4, Location__c = 'Sample library (fictional)'));
}
insert shifts;

Datetime now = Datetime.now();
List<Volunteer_Signup__c> signups = new List<Volunteer_Signup__c>();
for (Integer s = 0; s < shifts.size(); s++) {
    Volunteer_Shift__c shift = shifts[s];
    Boolean past = shift.Start__c < now;
    Integer wanted = past ? Math.mod(s * 3, 4) + 2 : Math.mod(s * 5, 7) + 1;
    if (!past && Math.mod(s, 3) == 0) {
        wanted = shift.Capacity__c.intValue() + 2; // a full shift with a waitlist
    }
    if (past) {
        wanted = Math.min(wanted, shift.Capacity__c.intValue());
    }
    for (Integer k = 0; k < wanted; k++) {
        Integer who = Math.mod(s * 7 + k * 5, 16); // the first 16 supporters volunteer
        Volunteer_Signup__c row = new Volunteer_Signup__c(Volunteer_Shift__c = shift.Id, Volunteer__c = people[who].Id);
        if (past) {
            row.Status__c = Math.mod(s + k, 9) == 0 ? 'No Show' : 'Attended';
        }
        signups.add(row);
    }
}
// Remove duplicate volunteer and shift pairs.
Map<String, Volunteer_Signup__c> unique = new Map<String, Volunteer_Signup__c>();
for (Volunteer_Signup__c row : signups) {
    unique.put(row.Volunteer_Shift__c + ':' + row.Volunteer__c, row);
}
insert unique.values(); // capacity and waitlist rules run here

// One time gifts over the last 20 months.
List<Decimal> amounts = new List<Decimal>{ 25, 50, 100, 250, 40, 75, 500, 1200, 35, 60 };
List<Gift__c> gifts = new List<Gift__c>();
Date today = Date.today();
for (Integer i = 0; i < 20; i++) {
    Id donorId = people[i + 4].Id; // supporters 5 to 24 give
    Integer pattern = Math.mod(i, 5);
    List<Integer> daysAgo;
    if (pattern == 0) {
        daysAgo = new List<Integer>{ 600, 480, 420 }; // lapsed
    } else if (pattern == 1) {
        daysAgo = new List<Integer>{ 20 + i }; // new this year
    } else if (pattern == 2) {
        daysAgo = new List<Integer>{ 540, 300, 90, 12 + i }; // retained
    } else if (pattern == 3) {
        daysAgo = new List<Integer>{ 380, 150 + i * 3 }; // retained
    } else {
        daysAgo = new List<Integer>{ 500 + i * 4 }; // lapsed after one gift
    }
    for (Integer k = 0; k < daysAgo.size(); k++) {
        gifts.add(new Gift__c(
            Donor__c = donorId,
            Program__c = Math.mod(i + k, 3) == 0 ? pantry.Id : fund.Id,
            Amount__c = amounts[Math.mod(i * 3 + k, amounts.size())],
            Gift_Date__c = today.addDays(-daysAgo[k]),
            Payment_Method__c = Math.mod(i, 2) == 0 ? 'Card' : 'Check',
            Status__c = 'Received'
        ));
    }
}
insert gifts; // donor rollups run, thank you tasks only for gifts in the last 30 days

// Recurring monthly donors, backfilled like the nightly job would.
List<Recurring_Gift__c> recurring = new List<Recurring_Gift__c>();
for (Integer i = 0; i < 4; i++) {
    Date start = today.addMonths(-(14 - i * 3));
    recurring.add(new Recurring_Gift__c(
        Donor__c = people[i * 5 + 2].Id,
        Program__c = fund.Id,
        Amount__c = new List<Decimal>{ 20, 35, 50, 15 }[i],
        Frequency__c = 'Monthly',
        Status__c = 'Active',
        Start_Date__c = start,
        Next_Gift_Date__c = start,
        Payment_Method__c = 'ACH'
    ));
}
insert recurring;
Integer installments = RecurringGiftService.generateDue(today);

System.debug('Loaded fictional sample data: ' + people.size() + ' supporters, ' + shifts.size() + ' shifts, ' + unique.size() + ' signups, ' + gifts.size() + ' one time gifts, ' + installments + ' recurring installments.');
