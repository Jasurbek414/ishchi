package uz.ishchi.app.seo;

import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import uz.ishchi.app.common.JobStatus;
import uz.ishchi.app.common.JobType;
import uz.ishchi.app.common.PaymentType;
import uz.ishchi.app.job.Job;
import uz.ishchi.app.job.JobRepository;
import uz.ishchi.app.job.JobSpecifications;
import uz.ishchi.app.landing.LandingService;
import uz.ishchi.app.landing.dto.LandingResponse;
import uz.ishchi.app.location.District;
import uz.ishchi.app.location.DistrictRepository;
import uz.ishchi.app.location.Region;
import uz.ishchi.app.location.RegionRepository;
import uz.ishchi.app.profession.Profession;
import uz.ishchi.app.profession.ProfessionRepository;
import uz.ishchi.app.profile.WorkerProfileRepository;
import uz.ishchi.app.settings.AppSettingsService;

import java.math.BigDecimal;
import java.text.NumberFormat;
import java.time.Instant;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.*;

/**
 * Privacy-safe public SEO projections: exposes only catalog metadata (job titles, regions,
 * professions, payment ranges, aggregate counts). Never exposes personal phone numbers,
 * user accounts, or exact GPS coordinates.
 */
@Service
@RequiredArgsConstructor
public class SeoService {

    private static final DateTimeFormatter DATE_FMT =
            DateTimeFormatter.ofPattern("yyyy-MM-dd").withZone(ZoneId.of("Asia/Tashkent"));

    private static final List<String> POPULAR_PROFS = List.of(
            "santexnik", "elektrik", "kunlik-ishchi", "kafelchi", "suvoqchi", "payvandchi",
            "gisht-teruvchi", "betonchi", "yuk-tashish", "konditsioner-ustasi", "avtomexanik", "kuryer"
    );

    private final JobRepository jobRepository;
    private final ProfessionRepository professionRepository;
    private final RegionRepository regionRepository;
    private final DistrictRepository districtRepository;
    private final WorkerProfileRepository workerProfileRepository;
    private final LandingService landingService;
    private final AppSettingsService appSettingsService;

    @Value("${app.base-url:https://uzbishchi.uz}")
    private String baseUrl;

    public record SeoStats(long activeJobs, long activeWorkers, long availableTodayWorkers, long professionsCount, long regionsCount) {}

    public record SeoProfessionLink(Long id, String name, String category, String slug, long activeJobs) {}

    public record SeoRegionLink(Long id, String name, String shortName, String slug, long activeJobs, long workersCount) {}

    public record SeoJobCard(
            Long id,
            String title,
            String descriptionSnippet,
            String fullDescription,
            String professionName,
            String professionSlug,
            String regionName,
            String regionSlug,
            String districtName,
            String paymentFormatted,
            BigDecimal rawPayment,
            PaymentType paymentType,
            JobType jobType,
            String jobTypeLabel,
            Integer workersNeeded,
            boolean urgent,
            String employerFirstName,
            Instant createdAt,
            Instant expiresAt
    ) {}

    public record SeoPriceRange(long sampleCount, String minFormatted, String medianFormatted, String maxFormatted, String unitLabel) {}

    public record SeoHomeSnapshot(
            LandingResponse landing,
            SeoStats stats,
            String botUsername,
            List<SeoProfessionLink> professions,
            List<SeoRegionLink> regions,
            List<SeoJobCard> latestJobs
    ) {}

    public record SeoCatalogPage(
            String title,
            String metaDescription,
            String metaKeywords,
            String canonicalUrl,
            String h1,
            String leadText,
            String queryText,
            SeoProfessionLink selectedProfession,
            SeoRegionLink selectedRegion,
            SeoSlugUtils.KeywordAlias keywordAlias,
            SeoPriceRange priceRange,
            long totalMatchingJobs,
            long regionWorkersCount,
            List<SeoJobCard> jobs,
            List<District> districts,
            List<SeoProfessionLink> allProfessions,
            List<SeoRegionLink> allRegions,
            String botUsername,
            SeoStats stats
    ) {}

    public String canonicalSiteRoot() {
        String configured = baseUrl != null && !baseUrl.isBlank() ? baseUrl.trim() : "https://uzbishchi.uz";
        if (configured.contains("://api.")) {
            configured = configured.replace("://api.", "://");
        }
        return configured.replaceAll("/+$", "");
    }

    @Transactional(readOnly = true)
    public SeoHomeSnapshot getHomeSnapshot() {
        LandingResponse landing = safeLanding();
        String bot = safeBotUsername();
        List<SeoProfessionLink> profs = loadProfessionsWithCounts();
        List<SeoRegionLink> regions = loadRegionsWithCounts();
        List<SeoJobCard> latest = loadRecentActiveJobs(12);
        SeoStats stats = computeStats(profs.size(), regions.size());
        return new SeoHomeSnapshot(landing, stats, bot, profs, regions, latest);
    }

    @Transactional(readOnly = true)
    public SeoCatalogPage getJobsCatalogPage(String q, String kasbSlug, String hududSlug, String canonicalPath,
                                             String customTitle, String customDescription, String customKeywords, String customH1) {
        List<SeoProfessionLink> profs = loadProfessionsWithCounts();
        List<SeoRegionLink> regions = loadRegionsWithCounts();
        SeoProfessionLink selectedProf = kasbSlug != null ? findProfessionBySlug(profs, kasbSlug).orElse(null) : null;
        SeoRegionLink selectedRegion = hududSlug != null ? findRegionBySlug(regions, hududSlug).orElse(null) : null;
        SeoSlugUtils.KeywordAlias alias = kasbSlug != null ? SeoSlugUtils.findKeywordAlias(kasbSlug).orElse(null) : null;

        List<Long> matchedProfIds = resolveMatchedProfessionIds(profs, selectedProf, alias);
        Specification<Job> spec = buildPublicJobSpec(
                matchedProfIds,
                selectedRegion != null ? selectedRegion.id() : null,
                alias,
                q
        );

        var page = jobRepository.findAll(spec, PageRequest.of(0, 30,
                Sort.by(Sort.Order.desc("urgent"), Sort.Order.desc("createdAt"))));
        List<SeoJobCard> cards = page.getContent().stream().map(this::toJobCard).toList();

        List<District> districts = selectedRegion != null
                ? districtRepository.findByRegionIdOrderByNameAsc(selectedRegion.id())
                : List.of();
        SeoPriceRange priceRange = computePriceRange(
                selectedProf != null ? selectedProf.id() : (matchedProfIds.size() == 1 ? matchedProfIds.get(0) : null),
                selectedRegion != null ? selectedRegion.id() : null
        );
        SeoStats stats = computeStats(profs.size(), regions.size());

        return new SeoCatalogPage(
                customTitle,
                customDescription,
                customKeywords,
                canonicalSiteRoot() + canonicalPath,
                customH1,
                customDescription,
                q,
                selectedProf,
                selectedRegion,
                alias,
                priceRange,
                page.getTotalElements(),
                selectedRegion != null ? selectedRegion.workersCount() : stats.activeWorkers(),
                cards,
                districts,
                profs,
                regions,
                safeBotUsername(),
                stats
        );
    }

    public record ProfessionLookupResult(
            boolean found,
            String redirectCanonicalSlug,
            SeoCatalogPage page
    ) {}

    @Transactional(readOnly = true)
    public ProfessionLookupResult getProfessionPage(String rawSlug) {
        String slug = SeoSlugUtils.slugify(rawSlug);
        String redirected = SeoSlugUtils.TYPO_REDIRECTS.get(slug);
        if (redirected != null && !redirected.equals(slug)) {
            return new ProfessionLookupResult(true, redirected, null);
        }

        List<SeoProfessionLink> profs = loadProfessionsWithCounts();
        SeoSlugUtils.KeywordAlias alias = SeoSlugUtils.findKeywordAlias(slug).orElse(null);
        SeoProfessionLink prof = findProfessionBySlug(profs, slug).orElse(null);

        if (alias == null && prof == null) {
            return new ProfessionLookupResult(false, null, null);
        }

        String title;
        String desc;
        String keywords;
        String h1;
        String canonicalPath;

        if (alias != null) {
            canonicalPath = "/kasb/" + alias.canonicalSlug();
            title = alias.title();
            desc = alias.description();
            keywords = alias.keywords();
            h1 = alias.h1();
        } else {
            canonicalPath = "/kasb/" + prof.slug();
            String lower = prof.name().toLowerCase(Locale.ROOT);
            title = prof.name() + " xizmati va ishlari — O'zbekistonda " + lower + " topish | Ishchi";
            h1 = prof.name() + " — ustalar, buyurtmalar va vakansiyalar";
            desc = "O'zbekiston bo'ylab malakali " + lower + " ustasini toping yoki " + lower + " bo'yicha yangi buyurtma va kunlik ishlarga ariza bering. Vositachisiz to'g'ridan-to'g'ri bog'lanish.";
            keywords = lower + ", " + lower + " kerak, " + lower + " xizmati, " + lower + " vakansiya, " + lower + " ish bor, usta, ishchi, uzbishchi";
        }

        SeoCatalogPage page = getJobsCatalogPage(null, slug, null, canonicalPath, title, desc, keywords, h1);
        return new ProfessionLookupResult(true, null, page);
    }

    public record RegionLookupResult(
            boolean found,
            String redirectCanonicalSlug,
            SeoCatalogPage page
    ) {}

    @Transactional(readOnly = true)
    public RegionLookupResult getRegionPage(String rawRegionSlug) {
        String slug = SeoSlugUtils.slugify(rawRegionSlug);
        String aliasTarget = SeoSlugUtils.REGION_SHORT_ALIASES.get(slug);
        if (aliasTarget != null && !aliasTarget.equals(slug)) {
            return new RegionLookupResult(true, aliasTarget, null);
        }
        List<SeoRegionLink> regions = loadRegionsWithCounts();
        SeoRegionLink reg = findRegionBySlug(regions, slug).orElse(null);
        if (reg == null) {
            return new RegionLookupResult(false, null, null);
        }

        String shortName = reg.shortName();
        String title = shortName + "da ish bor, vakansiya, mardikor, hasharchi va ustalar | Ishchi";
        String h1 = reg.name() + "da ishlar, ustalar va kunlik vakansiyalar";
        String desc = reg.name() + " va uning barcha tumanlarida kunlik hamda doimiy ishlar, hasharchi va mardikor xizmatlari, santexnik, elektrik, quruvchi va boshqa ustalar.";
        String keywords = shortName.toLowerCase(Locale.ROOT) + " ish, " + shortName.toLowerCase(Locale.ROOT) + " vakansiya, "
                + shortName.toLowerCase(Locale.ROOT) + " usta, " + shortName.toLowerCase(Locale.ROOT) + " hasharchi, "
                + shortName.toLowerCase(Locale.ROOT) + " mardikor, " + shortName.toLowerCase(Locale.ROOT) + " ish bor";

        SeoCatalogPage page = getJobsCatalogPage(null, null, reg.slug(), "/hudud/" + reg.slug(), title, desc, keywords, h1);
        return new RegionLookupResult(true, null, page);
    }

    @Transactional(readOnly = true)
    public Optional<SeoCatalogPage> getRegionProfessionPage(String rawRegionSlug, String rawKasbSlug) {
        String rSlug = SeoSlugUtils.REGION_SHORT_ALIASES.getOrDefault(SeoSlugUtils.slugify(rawRegionSlug), SeoSlugUtils.slugify(rawRegionSlug));
        String kSlug = SeoSlugUtils.TYPO_REDIRECTS.getOrDefault(SeoSlugUtils.slugify(rawKasbSlug), SeoSlugUtils.slugify(rawKasbSlug));

        List<SeoRegionLink> regions = loadRegionsWithCounts();
        List<SeoProfessionLink> profs = loadProfessionsWithCounts();
        SeoRegionLink reg = findRegionBySlug(regions, rSlug).orElse(null);
        SeoSlugUtils.KeywordAlias alias = SeoSlugUtils.findKeywordAlias(kSlug).orElse(null);
        SeoProfessionLink prof = findProfessionBySlug(profs, kSlug).orElse(null);

        if (reg == null || (alias == null && prof == null)) {
            return Optional.empty();
        }

        String tradeName = alias != null ? alias.canonicalSlug().replace('-', ' ') : prof.name();
        String tradeTitle = alias != null ? capitalize(tradeName) : prof.name();
        String shortReg = reg.shortName();
        String canonical = "/hudud/" + reg.slug() + "/" + (alias != null ? alias.canonicalSlug() : prof.slug());

        String title = shortReg + "da " + tradeTitle.toLowerCase(Locale.ROOT) + " — vakansiyalar va ustalar | Ishchi";
        String h1 = reg.name() + "da " + tradeTitle.toLowerCase(Locale.ROOT) + " xizmatlari va ishlari";
        String desc = reg.name() + " hududida " + tradeTitle.toLowerCase(Locale.ROOT) + " bo'yicha faol buyurtmalar, bozor narxlari va tasdiqlangan mutaxassislar.";
        String keywords = shortReg.toLowerCase(Locale.ROOT) + " " + tradeTitle.toLowerCase(Locale.ROOT) + ", "
                + tradeTitle.toLowerCase(Locale.ROOT) + " " + shortReg.toLowerCase(Locale.ROOT) + ", vakansiya, usta, ishchi";

        return Optional.of(getJobsCatalogPage(null, kSlug, reg.slug(), canonical, title, desc, keywords, h1));
    }

    @Transactional(readOnly = true)
    public Optional<SeoJobCard> getPublicJobById(Long id) {
        if (id == null) return Optional.empty();
        Specification<Job> spec = JobSpecifications.status(JobStatus.ACTIVE)
                .and(JobSpecifications.notBlocked())
                .and((root, query, cb) -> cb.equal(root.get("id"), id));
        return jobRepository.findAll(spec, PageRequest.of(0, 1))
                .getContent()
                .stream()
                .findFirst()
                .map(this::toJobCard);
    }

    @Transactional(readOnly = true)
    public String generateSitemapXml() {
        String root = canonicalSiteRoot();
        String today = DATE_FMT.format(Instant.now());

        List<SeoProfessionLink> profs = loadProfessionsWithCounts();
        List<SeoRegionLink> regions = loadRegionsWithCounts();
        List<SeoJobCard> jobs = loadRecentActiveJobs(200);

        StringBuilder sb = new StringBuilder(16_384);
        sb.append("<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n");
        sb.append("<urlset xmlns=\"http://www.sitemaps.org/schemas/sitemap/0.9\">\n");

        appendUrl(sb, root + "/", today, "daily", "1.0");
        appendUrl(sb, root + "/vakansiyalar", today, "hourly", "0.95");
        appendUrl(sb, root + "/ish-bor", today, "hourly", "0.95");
        appendUrl(sb, root + "/ustalar", today, "daily", "0.9");
        appendUrl(sb, root + "/xodimlar", today, "daily", "0.9");

        Set<String> addedKasb = new HashSet<>();
        for (SeoSlugUtils.KeywordAlias alias : SeoSlugUtils.KEYWORD_ALIASES) {
            if (addedKasb.add(alias.canonicalSlug())) {
                appendUrl(sb, root + "/kasb/" + alias.canonicalSlug(), today, "daily", "0.9");
            }
        }
        for (SeoProfessionLink p : profs) {
            if (addedKasb.add(p.slug())) {
                appendUrl(sb, root + "/kasb/" + p.slug(), today, "daily", "0.85");
            }
        }

        for (SeoRegionLink r : regions) {
            appendUrl(sb, root + "/hudud/" + r.slug(), today, "daily", "0.85");
            for (String pop : POPULAR_PROFS) {
                if (addedKasb.contains(pop)) {
                    appendUrl(sb, root + "/hudud/" + r.slug() + "/" + pop, today, "daily", "0.75");
                }
            }
            for (SeoSlugUtils.KeywordAlias alias : SeoSlugUtils.KEYWORD_ALIASES) {
                appendUrl(sb, root + "/hudud/" + r.slug() + "/" + alias.canonicalSlug(), today, "daily", "0.75");
            }
        }

        for (SeoJobCard job : jobs) {
            String lastMod = job.createdAt() != null ? DATE_FMT.format(job.createdAt()) : today;
            appendUrl(sb, root + "/ish/" + job.id(), lastMod, "daily", "0.7");
        }

        appendUrl(sb, root + "/privacy.html", "2026-10-28", "monthly", "0.3");
        sb.append("</urlset>\n");
        return sb.toString();
    }

    private static void appendUrl(StringBuilder sb, String loc, String lastmod, String freq, String priority) {
        sb.append("  <url><loc>").append(loc).append("</loc>")
                .append("<lastmod>").append(lastmod).append("</lastmod>")
                .append("<changefreq>").append(freq).append("</changefreq>")
                .append("<priority>").append(priority).append("</priority></url>\n");
    }

    private List<SeoProfessionLink> loadProfessionsWithCounts() {
        List<Profession> profs = professionRepository.findByActiveTrueOrderByCategoryAscNameAsc();
        Map<Long, Long> counts = new HashMap<>();
        try {
            for (Object[] row : jobRepository.countByProfessionGrouped()) {
                if (row != null && row.length >= 2 && row[0] != null && row[1] != null) {
                    counts.put(((Number) row[0]).longValue(), ((Number) row[1]).longValue());
                }
            }
        } catch (Exception ignored) {}
        return profs.stream()
                .map(p -> new SeoProfessionLink(
                        p.getId(),
                        p.getName(),
                        p.getCategory(),
                        SeoSlugUtils.slugify(p.getName()),
                        counts.getOrDefault(p.getId(), 0L)
                ))
                .toList();
    }

    private List<SeoRegionLink> loadRegionsWithCounts() {
        List<Region> regions = regionRepository.findAll(Sort.by("id"));
        Map<Long, Long> jobCounts = new HashMap<>();
        Map<Long, Long> workerCounts = new HashMap<>();
        try {
            for (Object[] row : jobRepository.countActiveJobsByRegionGrouped()) {
                if (row != null && row.length >= 2 && row[0] != null) {
                    jobCounts.put(((Number) row[0]).longValue(), ((Number) row[1]).longValue());
                }
            }
        } catch (Exception ignored) {}
        try {
            for (Object[] row : workerProfileRepository.countWorkersByRegionGrouped()) {
                if (row != null && row.length >= 2 && row[0] != null) {
                    workerCounts.put(((Number) row[0]).longValue(), ((Number) row[1]).longValue());
                }
            }
        } catch (Exception ignored) {}
        return regions.stream()
                .map(r -> new SeoRegionLink(
                        r.getId(),
                        r.getName(),
                        SeoSlugUtils.regionShortName(r.getName()),
                        SeoSlugUtils.slugify(r.getName()),
                        jobCounts.getOrDefault(r.getId(), 0L),
                        workerCounts.getOrDefault(r.getId(), 0L)
                ))
                .toList();
    }

    private List<SeoJobCard> loadRecentActiveJobs(int limit) {
        Specification<Job> spec = JobSpecifications.status(JobStatus.ACTIVE)
                .and(JobSpecifications.notBlocked());
        return jobRepository.findAll(spec, PageRequest.of(0, limit,
                        Sort.by(Sort.Order.desc("urgent"), Sort.Order.desc("createdAt"))))
                .getContent()
                .stream()
                .map(this::toJobCard)
                .toList();
    }

    private Specification<Job> buildPublicJobSpec(List<Long> profIds, Long regionId,
                                                  SeoSlugUtils.KeywordAlias alias, String queryText) {
        Specification<Job> spec = JobSpecifications.status(JobStatus.ACTIVE)
                .and(JobSpecifications.notBlocked());
        if (regionId != null) {
            spec = spec.and(JobSpecifications.regionId(regionId));
        }
        if (queryText != null && !queryText.isBlank()) {
            spec = spec.and(JobSpecifications.search(queryText.trim()));
        } else if (alias != null) {
            Specification<Job> aliasSpec = null;
            if (!profIds.isEmpty()) {
                aliasSpec = (root, q, cb) -> root.get("profession").get("id").in(profIds);
            }
            for (String kw : alias.extraSearchTerms()) {
                Specification<Job> kwSpec = JobSpecifications.search(kw);
                aliasSpec = aliasSpec == null ? kwSpec : aliasSpec.or(kwSpec);
            }
            if (aliasSpec != null) {
                spec = spec.and(aliasSpec);
            }
        } else if (!profIds.isEmpty()) {
            spec = spec.and((root, q, cb) -> root.get("profession").get("id").in(profIds));
        }
        return spec;
    }

    private List<Long> resolveMatchedProfessionIds(List<SeoProfessionLink> all,
                                                   SeoProfessionLink selectedProf,
                                                   SeoSlugUtils.KeywordAlias alias) {
        if (alias != null) {
            Set<String> targets = new HashSet<>();
            for (String t : alias.targetProfessionNames()) {
                targets.add(t.toLowerCase(Locale.ROOT));
            }
            return all.stream()
                    .filter(p -> targets.contains(p.name().toLowerCase(Locale.ROOT)))
                    .map(SeoProfessionLink::id)
                    .toList();
        }
        return selectedProf != null ? List.of(selectedProf.id()) : List.of();
    }

    private Optional<SeoProfessionLink> findProfessionBySlug(List<SeoProfessionLink> profs, String slug) {
        String norm = SeoSlugUtils.slugify(slug);
        return profs.stream().filter(p -> p.slug().equals(norm)).findFirst();
    }

    private Optional<SeoRegionLink> findRegionBySlug(List<SeoRegionLink> regions, String slug) {
        String norm = SeoSlugUtils.slugify(slug);
        String resolved = SeoSlugUtils.REGION_SHORT_ALIASES.getOrDefault(norm, norm);
        return regions.stream()
                .filter(r -> r.slug().equals(resolved) || r.slug().equals(norm))
                .findFirst();
    }

    private SeoPriceRange computePriceRange(Long professionId, Long regionId) {
        if (professionId == null) return null;
        try {
            Object[] row = jobRepository.paymentPercentiles(professionId, regionId, PaymentType.DAILY_RATE.name());
            PaymentType unitType = PaymentType.DAILY_RATE;
            if (row == null || row.length < 6 || row[0] == null || ((Number) row[0]).longValue() < 2) {
                row = jobRepository.paymentPercentiles(professionId, regionId, PaymentType.FIXED.name());
                unitType = PaymentType.FIXED;
            }
            if (row == null || row.length < 6 || row[0] == null || ((Number) row[0]).longValue() < 2) {
                return null;
            }
            long count = ((Number) row[0]).longValue();
            BigDecimal min = toBigDecimal(row[1]);
            BigDecimal median = toBigDecimal(row[3]);
            BigDecimal max = toBigDecimal(row[5]);
            return new SeoPriceRange(
                    count,
                    formatUzs(min),
                    formatUzs(median),
                    formatUzs(max),
                    unitType == PaymentType.DAILY_RATE ? "kuniga" : "kelishuv / ishga"
            );
        } catch (Exception ignored) {
            return null;
        }
    }

    private static BigDecimal toBigDecimal(Object val) {
        if (val instanceof BigDecimal bd) return bd;
        if (val instanceof Number n) return BigDecimal.valueOf(n.doubleValue());
        return BigDecimal.ZERO;
    }

    private SeoStats computeStats(long profCount, long regionCount) {
        long activeJobs = 0;
        long workers = 0;
        long available = 0;
        try {
            activeJobs = jobRepository.countByStatusAndBlockedFalse(JobStatus.ACTIVE);
            workers = workerProfileRepository.count();
            available = workerProfileRepository.countByAvailableTrue();
        } catch (Exception ignored) {}
        return new SeoStats(activeJobs, workers, available, profCount, regionCount);
    }

    private LandingResponse safeLanding() {
        try {
            return landingService.get();
        } catch (Exception ignored) {
            return null;
        }
    }

    private String safeBotUsername() {
        try {
            var s = appSettingsService.get();
            if (s != null && s.telegramBotUsername() != null && !s.telegramBotUsername().isBlank()) {
                return s.telegramBotUsername();
            }
        } catch (Exception ignored) {}
        return "Uzbishchi_bot";
    }

    private SeoJobCard toJobCard(Job j) {
        String profName = j.getProfession() != null ? j.getProfession().getName() : "Ishchi";
        String regName = j.getRegion() != null ? j.getRegion().getName() : "O'zbekiston";
        String distName = j.getDistrict() != null ? j.getDistrict().getName() : "";
        String desc = j.getDescription() != null ? j.getDescription().trim() : "";
        String snippet = desc.length() > 165 ? desc.substring(0, 162) + "..." : desc;
        String empFirst = (j.getEmployer() != null && j.getEmployer().getFirstName() != null
                && !j.getEmployer().getFirstName().isBlank())
                ? j.getEmployer().getFirstName().trim()
                : "Ish beruvchi";
        String formattedPay;
        if (j.getPayment() == null || j.getPayment().compareTo(java.math.BigDecimal.ZERO) <= 0) {
            formattedPay = "Kelishiladi";
        } else {
            String unitSuffix = j.getPaymentType() == PaymentType.DAILY_RATE ? " so'm / kun" : " so'm";
            formattedPay = formatUzs(j.getPayment()) + unitSuffix;
        }
        String jobTypeLabel = switch (j.getJobType() != null ? j.getJobType() : JobType.DAILY) {
            case DAILY -> "Kunlik ish";
            case TEMPORARY -> "Vaqtinchalik ish";
            case PERMANENT -> "Doimiy ish";
        };
        return new SeoJobCard(
                j.getId(),
                j.getTitle(),
                snippet,
                desc,
                profName,
                SeoSlugUtils.slugify(profName),
                regName,
                SeoSlugUtils.slugify(regName),
                distName,
                formattedPay,
                j.getPayment(),
                j.getPaymentType(),
                j.getJobType(),
                jobTypeLabel,
                j.getWorkersNeeded(),
                j.isUrgent(),
                empFirst,
                j.getCreatedAt(),
                j.getExpiresAt()
        );
    }

    public static String formatUzs(BigDecimal amount) {
        if (amount == null) return "0";
        NumberFormat fmt = NumberFormat.getIntegerInstance(Locale.US);
        fmt.setGroupingUsed(true);
        return fmt.format(amount.longValue()).replace(",", " ");
    }

    private static String capitalize(String s) {
        if (s == null || s.isEmpty()) return "";
        return Character.toUpperCase(s.charAt(0)) + s.substring(1);
    }
}
