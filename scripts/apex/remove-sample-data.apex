// Removes the fictional sample data created by load-sample-data.apex.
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
