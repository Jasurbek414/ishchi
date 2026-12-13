package uz.ishchi.app.wallet;

/** Caller's preferred currency when paying for a paid platform action. */
public enum BillingPreference {
    AUTO,
    STARS,
    MONEY;

    public static BillingPreference fromApi(String raw) {
        if (raw == null || raw.isBlank()) {
            return AUTO;
        }
        return switch (raw.trim().toUpperCase()) {
            case "STARS" -> STARS;
            case "MONEY" -> MONEY;
            default -> AUTO;
        };
    }
}
