/**
 * Reads the Default Nonprofit_Setting__mdt record with safe fallbacks.
 * Built by Sooner Tech Solutions, https://soonertechsolutions.com
 */
public with sharing class NonprofitSettings {
    public static final Integer DEFAULT_LAPSED_DAYS = 365;
    public static final Integer DEFAULT_DUE_DAYS = 2;
    public static final Integer DEFAULT_WINDOW_DAYS = 30;
    public static final Decimal DEFAULT_MAJOR_GIFT = 1000;

    @TestVisible
    private static Nonprofit_Setting__mdt testOverride;
    private static Nonprofit_Setting__mdt cached;

    public static Nonprofit_Setting__mdt get() {
        if (testOverride != null) {
            return testOverride;
        }
        if (cached == null) {
            cached = Nonprofit_Setting__mdt.getInstance('Default');
            if (cached == null) {
                cached = new Nonprofit_Setting__mdt();
            }
        }
        return cached;
    }

    public static Integer lapsedAfterDays() {
        return positive(get().Lapsed_After_Days__c, DEFAULT_LAPSED_DAYS);
    }

    public static Integer thankYouDueDays() {
        Decimal value = get().Thank_You_Due_Days__c;
        return value == null || value < 0 ? DEFAULT_DUE_DAYS : value.intValue();
    }

    public static Integer thankYouWindowDays() {
        return positive(get().Thank_You_Window_Days__c, DEFAULT_WINDOW_DAYS);
    }

    public static Decimal majorGiftAmount() {
        Decimal value = get().Major_Gift_Amount__c;
        return value == null || value <= 0 ? DEFAULT_MAJOR_GIFT : value;
    }

    private static Integer positive(Decimal value, Integer fallback) {
        return value == null || value <= 0 ? fallback : value.intValue();
    }
}
