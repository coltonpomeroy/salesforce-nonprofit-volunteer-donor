/**
 * Shift capacity and waitlist, bulk safe.
 *  - New signups (blank or Confirmed) get a slot while the shift has room,
 *    otherwise they join the waitlist with the next position.
 *  - When a slot frees up (cancel, delete, capacity raised) the lowest waitlist
 *    position is promoted automatically.
 *  - Attended signups default their Hours to the shift length.
 *  - Shift Filled and Waitlisted counters and volunteer hour rollups stay current.
 * Built by Sooner Tech Solutions, https://soonertechsolutions.com
 */
public with sharing class ShiftSignupService {
    public static final String CONFIRMED = 'Confirmed';
    public static final String WAITLISTED = 'Waitlisted';
    public static final String ATTENDED = 'Attended';
    public static final String NO_SHOW = 'No Show';
    public static final String CANCELLED = 'Cancelled';
    public static final Set<String> HOLDS_SLOT = new Set<String>{ CONFIRMED, ATTENDED, NO_SHOW };

    private static Boolean promoting = false;

    public static void beforeInsert(List<Volunteer_Signup__c> rows) {
        List<Volunteer_Signup__c> wantSlot = new List<Volunteer_Signup__c>();
        List<Volunteer_Signup__c> wantWaitlist = new List<Volunteer_Signup__c>();
        for (Volunteer_Signup__c s : rows) {
            if (s.Status__c == null || s.Status__c == CONFIRMED) {
                wantSlot.add(s);
            } else if (s.Status__c == WAITLISTED) {
                wantWaitlist.add(s);
            }
        }
        applyCapacity(wantSlot, wantWaitlist, new Set<Id>());
        defaultHours(rows);
    }

    public static void beforeUpdate(List<Volunteer_Signup__c> rows, Map<Id, SObject> oldMap) {
        List<Volunteer_Signup__c> wantSlot = new List<Volunteer_Signup__c>();
        List<Volunteer_Signup__c> wantWaitlist = new List<Volunteer_Signup__c>();
        for (Volunteer_Signup__c s : rows) {
            Volunteer_Signup__c old = (Volunteer_Signup__c) oldMap.get(s.Id);
            Boolean movedShift = s.Volunteer_Shift__c != old.Volunteer_Shift__c;
            if (s.Status__c == CONFIRMED && !promoting && (movedShift || !HOLDS_SLOT.contains(old.Status__c))) {
                wantSlot.add(s);
            } else if (s.Status__c == WAITLISTED && (movedShift || old.Status__c != WAITLISTED)) {
                s.Waitlist_Position__c = null;
                wantWaitlist.add(s);
            }
            if (s.Status__c != WAITLISTED) {
                s.Waitlist_Position__c = null;
            }
        }
        applyCapacity(wantSlot, wantWaitlist, new Map<Id, SObject>(rows).keySet());
        defaultHours(rows);
    }

    public static void afterChange(List<Volunteer_Signup__c> rows, Map<Id, SObject> oldMap) {
        Set<Id> shiftIds = new Set<Id>();
        Set<Id> contactIds = new Set<Id>();
        for (Volunteer_Signup__c s : rows) {
            shiftIds.add(s.Volunteer_Shift__c);
            contactIds.add(s.Volunteer__c);
            if (oldMap != null && oldMap.containsKey(s.Id)) {
                Volunteer_Signup__c old = (Volunteer_Signup__c) oldMap.get(s.Id);
                shiftIds.add(old.Volunteer_Shift__c);
                contactIds.add(old.Volunteer__c);
            }
        }
        shiftIds.remove(null);
        contactIds.remove(null);
        if (!promoting) {
            promoteWaitlist(shiftIds);
        }
        refreshShiftCounts(shiftIds);
        VolunteerHoursService.recalc(contactIds);
    }

    /** Re-runs promotion for shifts whose capacity was raised. */
    public static void promoteWaitlist(Set<Id> shiftIds) {
        if (shiftIds.isEmpty()) {
            return;
        }
        Map<Id, Volunteer_Shift__c> shifts = new Map<Id, Volunteer_Shift__c>([SELECT Id, Capacity__c FROM Volunteer_Shift__c WHERE Id IN :shiftIds]);
        Map<Id, Integer> held = heldCounts(shifts.keySet(), new Set<Id>());
        List<Volunteer_Signup__c> promote = new List<Volunteer_Signup__c>();
        for (Volunteer_Signup__c w : [
            SELECT Id, Volunteer_Shift__c
            FROM Volunteer_Signup__c
            WHERE Volunteer_Shift__c IN :shifts.keySet() AND Status__c = :WAITLISTED
            ORDER BY Waitlist_Position__c ASC NULLS LAST, CreatedDate ASC
        ]) {
            Decimal capacity = shifts.get(w.Volunteer_Shift__c).Capacity__c;
            Integer count = held.get(w.Volunteer_Shift__c);
            if (capacity == null || count < capacity) {
                promote.add(new Volunteer_Signup__c(Id = w.Id, Status__c = CONFIRMED, Waitlist_Position__c = null, Promoted_From_Waitlist__c = true));
                held.put(w.Volunteer_Shift__c, count + 1);
            }
        }
        if (!promote.isEmpty()) {
            promoting = true;
            try {
                update promote;
            } finally {
                promoting = false;
            }
        }
    }

    private static void applyCapacity(List<Volunteer_Signup__c> wantSlot, List<Volunteer_Signup__c> wantWaitlist, Set<Id> excludeIds) {
        if (wantSlot.isEmpty() && wantWaitlist.isEmpty()) {
            return;
        }
        Set<Id> shiftIds = new Set<Id>();
        for (Volunteer_Signup__c s : wantSlot) {
            shiftIds.add(s.Volunteer_Shift__c);
        }
        for (Volunteer_Signup__c s : wantWaitlist) {
            shiftIds.add(s.Volunteer_Shift__c);
        }
        shiftIds.remove(null);
        // Lock the shifts so two people cannot take the last slot at once.
        Map<Id, Volunteer_Shift__c> shifts = new Map<Id, Volunteer_Shift__c>(
            [
                SELECT Id, Capacity__c
                FROM Volunteer_Shift__c
                WHERE Id IN :shiftIds
                FOR UPDATE
            ]
        );
        Map<Id, Integer> held = heldCounts(shifts.keySet(), excludeIds);
        Map<Id, Integer> lastPosition = new Map<Id, Integer>();
        for (Id shiftId : shifts.keySet()) {
            lastPosition.put(shiftId, 0);
        }
        for (AggregateResult ar : [
            SELECT Volunteer_Shift__c shiftId, MAX(Waitlist_Position__c) pos
            FROM Volunteer_Signup__c
            WHERE Volunteer_Shift__c IN :shifts.keySet() AND Status__c = :WAITLISTED AND Id NOT IN :excludeIds
            GROUP BY Volunteer_Shift__c
        ]) {
            Decimal pos = (Decimal) ar.get('pos');
            lastPosition.put((Id) ar.get('shiftId'), pos == null ? 0 : pos.intValue());
        }

        for (Volunteer_Signup__c s : wantSlot) {
            Volunteer_Shift__c shift = shifts.get(s.Volunteer_Shift__c);
            if (shift == null) {
                continue;
            }
            Integer count = held.get(shift.Id);
            if (shift.Capacity__c == null || count < shift.Capacity__c) {
                s.Status__c = CONFIRMED;
                s.Waitlist_Position__c = null;
                held.put(shift.Id, count + 1);
            } else {
                s.Status__c = WAITLISTED;
                Integer next = lastPosition.get(shift.Id) + 1;
                s.Waitlist_Position__c = next;
                lastPosition.put(shift.Id, next);
            }
        }
        for (Volunteer_Signup__c s : wantWaitlist) {
            if (s.Waitlist_Position__c == null && shifts.containsKey(s.Volunteer_Shift__c)) {
                Integer next = lastPosition.get(s.Volunteer_Shift__c) + 1;
                s.Waitlist_Position__c = next;
                lastPosition.put(s.Volunteer_Shift__c, next);
            }
        }
    }

    private static Map<Id, Integer> heldCounts(Set<Id> shiftIds, Set<Id> excludeIds) {
        Map<Id, Integer> held = new Map<Id, Integer>();
        for (Id shiftId : shiftIds) {
            held.put(shiftId, 0);
        }
        for (AggregateResult ar : [
            SELECT Volunteer_Shift__c shiftId, COUNT(Id) total
            FROM Volunteer_Signup__c
            WHERE Volunteer_Shift__c IN :shiftIds AND Status__c IN :HOLDS_SLOT AND Id NOT IN :excludeIds
            GROUP BY Volunteer_Shift__c
        ]) {
            held.put((Id) ar.get('shiftId'), (Integer) ar.get('total'));
        }
        return held;
    }

    private static void defaultHours(List<Volunteer_Signup__c> rows) {
        Set<Id> shiftIds = new Set<Id>();
        for (Volunteer_Signup__c s : rows) {
            if (s.Status__c == ATTENDED && s.Hours__c == null) {
                shiftIds.add(s.Volunteer_Shift__c);
            }
        }
        shiftIds.remove(null);
        if (shiftIds.isEmpty()) {
            return;
        }
        Map<Id, Volunteer_Shift__c> shifts = new Map<Id, Volunteer_Shift__c>(
            [
                SELECT Id, Duration_Hours__c
                FROM Volunteer_Shift__c
                WHERE Id IN :shiftIds
            ]
        );
        for (Volunteer_Signup__c s : rows) {
            if (s.Status__c == ATTENDED && s.Hours__c == null && shifts.containsKey(s.Volunteer_Shift__c)) {
                s.Hours__c = shifts.get(s.Volunteer_Shift__c).Duration_Hours__c;
            }
        }
    }

    public static void refreshShiftCounts(Set<Id> shiftIds) {
        if (shiftIds.isEmpty()) {
            return;
        }
        Map<Id, Volunteer_Shift__c> updates = new Map<Id, Volunteer_Shift__c>();
        for (Id shiftId : shiftIds) {
            updates.put(shiftId, new Volunteer_Shift__c(Id = shiftId, Filled__c = 0, Waitlisted__c = 0));
        }
        for (AggregateResult ar : [
            SELECT Volunteer_Shift__c shiftId, Status__c status, COUNT(Id) total
            FROM Volunteer_Signup__c
            WHERE Volunteer_Shift__c IN :shiftIds AND (Status__c IN :HOLDS_SLOT OR Status__c = :WAITLISTED)
            GROUP BY Volunteer_Shift__c, Status__c
        ]) {
            Volunteer_Shift__c shift = updates.get((Id) ar.get('shiftId'));
            Integer total = (Integer) ar.get('total');
            if ((String) ar.get('status') == WAITLISTED) {
                shift.Waitlisted__c += total;
            } else {
                shift.Filled__c += total;
            }
        }
        update updates.values();
    }
}
