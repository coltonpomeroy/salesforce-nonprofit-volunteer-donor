@IsTest
private class NonprofitSettingsTest {
    @IsTest
    static void deployedDefaultsArePositive() {
        Assert.isTrue(NonprofitSettings.lapsedAfterDays() > 0);
        Assert.isTrue(NonprofitSettings.thankYouDueDays() >= 0);
        Assert.isTrue(NonprofitSettings.thankYouWindowDays() > 0);
        Assert.isTrue(NonprofitSettings.majorGiftAmount() > 0);
    }

    @IsTest
    static void blankValuesFallBack() {
        NonprofitSettings.testOverride = new Nonprofit_Setting__mdt();
        Assert.areEqual(NonprofitSettings.DEFAULT_LAPSED_DAYS, NonprofitSettings.lapsedAfterDays());
        Assert.areEqual(NonprofitSettings.DEFAULT_DUE_DAYS, NonprofitSettings.thankYouDueDays());
        Assert.areEqual(NonprofitSettings.DEFAULT_WINDOW_DAYS, NonprofitSettings.thankYouWindowDays());
        Assert.areEqual(NonprofitSettings.DEFAULT_MAJOR_GIFT, NonprofitSettings.majorGiftAmount());
    }
}
