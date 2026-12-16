package uz.ishchi.app.seo;

import java.text.Normalizer;
import java.util.*;

/**
 * Normalizes Uzbek profession/region names into stable ASCII URL slugs and resolves
 * high-volume local search aliases (e.g., hasharchi, hahasharchi, mardikor, hodim, xodim).
 */
public final class SeoSlugUtils {

    private SeoSlugUtils() {
    }

    public record KeywordAlias(
            String canonicalSlug,
            String title,
            String h1,
            String description,
            String keywords,
            List<String> targetProfessionNames,
            List<String> extraSearchTerms
    ) {}

    public static final Map<String, String> TYPO_REDIRECTS = Map.ofEntries(
            Map.entry("hahasharchi", "hasharchi"),
            Map.entry("xasharchi", "hasharchi"),
            Map.entry("hasharchilar", "hasharchi"),
            Map.entry("mardikorlar", "mardikor"),
            Map.entry("mardikor-bozor", "mardikor"),
            Map.entry("hodim", "xodim"),
            Map.entry("hodimlar", "xodim"),
            Map.entry("xodimlar", "xodim"),
            Map.entry("quruvchilar", "quruvchi"),
            Map.entry("santexniklar", "santexnik"),
            Map.entry("elektriklar", "elektrik"),
            Map.entry("ishchilar", "kunlik-ishchi")
    );

    public static final List<KeywordAlias> KEYWORD_ALIASES = List.of(
            new KeywordAlias(
                    "hasharchi",
                    "Hasharchi kerak va kunlik hasharchi ishlari — O'zbekistonda hasharchi topish | Ishchi",
                    "Hasharchi va kunlik yordamchilar — O'zbekiston bo'ylab",
                    "Hasharchi (kunlik yordamchi) izlayapsizmi yoki hasharchi sifatida kunlik ish qidiryapsizmi? Ishchi platformasida Toshkent, Namangan, Samarqand, Andijon, Farg'ona va barcha viloyatlarda vositachisiz hasharchi toping.",
                    "hasharchi, hahasharchi, xasharchi, hasharchi kerak, hashar, kunlik ishchi, yordamchi ishchi, kunlik ish, toshkent hasharchi, mardikor",
                    List.of("Kunlik ishchi", "Yuk tashuvchi", "Yuk tashish", "Uy tozalash"),
                    List.of("hasharchi", "hashar", "yordamchi", "kunlik", "tozalash")
            ),
            new KeywordAlias(
                    "mardikor",
                    "Mardikor va kunlik ishchilar birjasi — O'zbekistonda mardikor topish | Ishchi",
                    "Mardikor va kunlik ishchilar — vositachisiz bog'laning",
                    "Ko'cha mardikor bozoriga chiqmasdan uydan turib ishonchli mardikor va kunlik ishchi toping. Ishchilar uchun esa kunlik ish bor e'lonlari va to'g'ridan-to'g'ri buyurtmalar — 14 viloyatda bepul.",
                    "mardikor, mardikor kerak, mardikor bozori, kunlik ishchi, kunlik ish, ish bor, ishchi kerak, yuk tashuvchi, betonchi",
                    List.of("Kunlik ishchi", "Yuk tashuvchi", "Betonchi", "G'isht teruvchi"),
                    List.of("mardikor", "kunlik", "ishchi", "yuk")
            ),
            new KeywordAlias(
                    "quruvchi",
                    "Quruvchi ustalar va qurilish ishlari — g'isht teruvchi, betonchi, suvoqchi | Ishchi",
                    "Quruvchi ustalar va qurilish vakansiyalari",
                    "O'zbekiston bo'ylab malakali quruvchi ustalar: g'isht teruvchi, betonchi, suvoqchi, kafelchi, tom yopuvchi, bo'yoqchi va payvandchilar. Buyurtma bering yoki qurilishdan ish toping.",
                    "quruvchi, qurilish ishlari, usta kerak, gisht teruvchi, betonchi, suvoqchi, kafelchi, tom yopuvchi, payvandchi",
                    List.of("G'isht teruvchi", "Betonchi", "Suvoqchi", "Kafelchi", "Tom yopuvchi", "Bo'yoqchi", "Payvandchi"),
                    List.of("qurilish", "quruvchi", "ta'mir", "remont")
            ),
            new KeywordAlias(
                    "xodim",
                    "Xodim topish va hodimlar uchun vakansiyalar — Ishchi platformasi",
                    "Xodimlar, mutaxassislar va doimiy ish o'rinlari",
                    "Biznesingiz uchun sotuvchi, ombor ishchisi, oshpaz, ofitsiant, kuryer va malakali xodimlar (hodimlar) toping yoki O'zbekiston bo'ylab yangi vakansiyalarga ariza topshiring.",
                    "xodim, hodim, xodim kerak, hodim kerak, vakansiya, ish o'rni, sotuvchi, ombor ishchisi, oshpaz, kuryer, doimiy ish",
                    List.of("Sotuvchi", "Ombor ishchisi", "Oshpaz", "Ofitsiant", "Kuryer"),
                    List.of("xodim", "hodim", "doimiy", "vakansiya", "sotuvchi")
            )
    );

    public static final Map<String, String> REGION_SHORT_ALIASES = Map.ofEntries(
            Map.entry("toshkent", "toshkent-shahri"),
            Map.entry("namangan", "namangan-viloyati"),
            Map.entry("andijon", "andijon-viloyati"),
            Map.entry("fargona", "fargona-viloyati"),
            Map.entry("samarqand", "samarqand-viloyati"),
            Map.entry("buxoro", "buxoro-viloyati"),
            Map.entry("qashqadaryo", "qashqadaryo-viloyati"),
            Map.entry("qarshi", "qashqadaryo-viloyati"),
            Map.entry("surxondaryo", "surxondaryo-viloyati"),
            Map.entry("termez", "surxondaryo-viloyati"),
            Map.entry("termiz", "surxondaryo-viloyati"),
            Map.entry("jizzax", "jizzax-viloyati"),
            Map.entry("sirdaryo", "sirdaryo-viloyati"),
            Map.entry("guliston", "sirdaryo-viloyati"),
            Map.entry("navoiy", "navoiy-viloyati"),
            Map.entry("xorazm", "xorazm-viloyati"),
            Map.entry("urganch", "xorazm-viloyati"),
            Map.entry("qoraqalpogiston", "qoraqalpogiston-respublikasi"),
            Map.entry("nukus", "qoraqalpogiston-respublikasi")
    );

    public static Optional<KeywordAlias> findKeywordAlias(String slug) {
        if (slug == null || slug.isBlank()) return Optional.empty();
        String norm = slugify(slug);
        String resolved = TYPO_REDIRECTS.getOrDefault(norm, norm);
        return KEYWORD_ALIASES.stream().filter(a -> a.canonicalSlug().equals(resolved)).findFirst();
    }

    public static String slugify(String raw) {
        if (raw == null || raw.isBlank()) return "";
        String cleaned = raw.trim().toLowerCase(Locale.ROOT)
                .replace("o'", "o")
                .replace("o‘", "o")
                .replace("o’", "o")
                .replace("oʻ", "o")
                .replace("o`", "o")
                .replace("g'", "g")
                .replace("g‘", "g")
                .replace("g’", "g")
                .replace("gʻ", "g")
                .replace("g`", "g")
                .replace("'", "")
                .replace("‘", "")
                .replace("’", "")
                .replace("ʻ", "")
                .replace("`", "")
                .replace("sh", "sh")
                .replace("ch", "ch");
        String decomposed = Normalizer.normalize(cleaned, Normalizer.Form.NFKD)
                .replaceAll("\\p{M}", "");
        String slug = decomposed
                .replaceAll("[^a-z0-9]+", "-")
                .replaceAll("^-+|-+$", "");
        return slug;
    }

    public static String regionShortName(String regionName) {
        if (regionName == null) return "";
        return regionName
                .replace(" viloyati", "")
                .replace(" shahri", "")
                .replace(" Respublikasi", "")
                .trim();
    }
}
