/**
 * Test data builders. Every record is fictional.
 */
@IsTest
public class NonprofitTestFactory {
    public static Program__c program(String name) {
        Program__c p = new Program__c(Name = name, Program_Type__c = 'Both', Active__c = true);
        insert p;
        return p;
    }

    public static Volunteer_Shift__c shift(Id programId, Integer capacity, Integer daysFromNow, Integer hours) {
        Datetime start = Datetime.now().addDays(daysFromNow);
        return new Volunteer_Shift__c(Name = 'Test Shift', Program__c = programId, Capacity__c = capacity, Start__c = start, End__c = start.addHours(hours));
    }

    public static List<Contact> contacts(Integer count) {
        List<Contact> result = new List<Contact>();
        for (Integer i = 0; i < count; i++) {
            result.add(new Contact(FirstName = 'Test', LastName = 'Supporter ' + i));
        }
        insert result;
        return result;
    }

    public static Volunteer_Signup__c signup(Id shiftId, Id contactId) {
        return new Volunteer_Signup__c(Volunteer_Shift__c = shiftId, Volunteer__c = contactId);
    }

    public static Gift__c gift(Id contactId, Decimal amount, Date giftDate) {
        return new Gift__c(Donor__c = contactId, Amount__c = amount, Gift_Date__c = giftDate);
    }

    /** Gives the running user the app permission set for USER_MODE queries. Call before System.runAs. */
    public static void grantAppPermissions() {
        PermissionSet ps = [
            SELECT Id
            FROM PermissionSet
            WHERE Name = 'Nonprofit_Hub_Admin'
            LIMIT 1
        ];
        Integer existing = [
            SELECT COUNT()
            FROM PermissionSetAssignment
            WHERE AssigneeId = :UserInfo.getUserId() AND PermissionSetId = :ps.Id
        ];
        if (existing == 0) {
            System.runAs(new User(Id = UserInfo.getUserId())) {
                insert new PermissionSetAssignment(AssigneeId = UserInfo.getUserId(), PermissionSetId = ps.Id);
            }
        }
    }
}
