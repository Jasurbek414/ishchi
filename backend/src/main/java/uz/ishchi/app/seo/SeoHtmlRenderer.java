package uz.ishchi.app.seo;

import org.springframework.web.util.HtmlUtils;
import uz.ishchi.app.common.PaymentType;
import uz.ishchi.app.location.District;

import java.time.Instant;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.time.temporal.ChronoUnit;
import java.util.List;

/**
 * Generates fast, semantic, dependency-free HTML5 + JSON-LD pages for search crawlers and web
 * visitors across /vakansiyalar, /ish-bor, /ustalar, /xodimlar, /kasb/*, /hudud/*, and /ish/*.
 */
public final class SeoHtmlRenderer {

    private static final String PLAY_STORE_URL =
            "https://play.google.com/store/apps/details?id=uz.ecos.ishchi.app";

    private static final DateTimeFormatter DATE_UZ_FMT =
            DateTimeFormatter.ofPattern("dd.MM.yyyy").withZone(ZoneId.of("Asia/Tashkent"));

    private SeoHtmlRenderer() {
    }

    public static String injectHomeSeoFallback(String baseHtml, SeoService.SeoHomeSnapshot snap, String siteRoot) {
        if (baseHtml == null || snap == null) return baseHtml;
        String botUrl = "https://t.me/" + esc(snap.botUsername());

        StringBuilder ssr = new StringBuilder(4096);
        ssr.append("<div id=\"root\">");
        ssr.append("<div class=\"seo-preload\" style=\"max-width:1120px;margin:0 auto;padding:32px 20px;font-family:system-ui,-apple-system,sans-serif;color:#0f172a\">");
        ssr.append("<header style=\"display:flex;justify-content:space-between;align-items:center;padding-bottom:24px\">");
        ssr.append("<a href=\"/\" style=\"font-weight:800;font-size:20px;color:#0f172a;text-decoration:none\">Ishchi</a>");
        ssr.append("<nav style=\"display:flex;gap:16px;flex-wrap:wrap\">");
        ssr.append("<a href=\"/vakansiyalar\">Vakansiyalar va ish bor</a>");
        ssr.append("<a href=\"/kasb/hasharchi\">Hasharchi</a>");
        ssr.append("<a href=\"/kasb/mardikor\">Mardikor</a>");
        ssr.append("<a href=\"/kasb/santexnik\">Santexnik</a>");
        ssr.append("<a href=\"/kasb/elektrik\">Elektrik</a>");
        ssr.append("<a href=\"/xodimlar\">Xodimlar</a>");
        ssr.append("</nav></header>");

        String h1 = snap.landing() != null && snap.landing().heroTitle() != null
                ? snap.landing().heroTitle()
                : "O'zbekistonda ish, hasharchi, mardikor, vakansiya va ustalar — vositachisiz bevosita";
        String sub = snap.landing() != null && snap.landing().heroSubtitle() != null
                ? snap.landing().heroSubtitle()
                : "Ishchi — O'zbekiston bo'ylab ish beruvchi va ishchini vositachisiz bog'laydigan platforma.";

        ssr.append("<main>");
        ssr.append("<h1>").append(esc(h1)).append("</h1>");
        ssr.append("<p>").append(esc(sub)).append("</p>");
        ssr.append("<p>");
        ssr.append("<a href=\"").append(PLAY_STORE_URL).append("\">Google Play orqali yuklab olish</a> · ");
        ssr.append("<a href=\"").append(botUrl).append("\">Telegram bot (@").append(esc(snap.botUsername())).append(")</a> · ");
        ssr.append("<a href=\"/vakansiyalar\">Barcha faol vakansiyalar (").append(snap.stats().activeJobs()).append(" ta)</a>");
        ssr.append("</p>");

        ssr.append("<section><h2>Mashhur kasblar va xizmatlar (ishchi, hasharchi, mardikor, usta)</h2><ul>");
        ssr.append("<li><a href=\"/kasb/hasharchi\">Hasharchi va kunlik yordamchilar</a></li>");
        ssr.append("<li><a href=\"/kasb/mardikor\">Mardikor va kunlik ishchilar</a></li>");
        ssr.append("<li><a href=\"/kasb/quruvchi\">Quruvchi ustalar</a></li>");
        ssr.append("<li><a href=\"/kasb/xodim\">Xodimlar va doimiy vakansiyalar</a></li>");
        for (SeoService.SeoProfessionLink p : snap.professions()) {
            ssr.append("<li><a href=\"/kasb/").append(esc(p.slug())).append("\">")
                    .append(esc(p.name())).append(" (").append(p.activeJobs()).append(")</a></li>");
        }
        ssr.append("</ul></section>");

        ssr.append("<section><h2>O'zbekiston hududlari bo'yicha ish bor</h2><ul>");
        for (SeoService.SeoRegionLink r : snap.regions()) {
            ssr.append("<li><a href=\"/hudud/").append(esc(r.slug())).append("\">")
                    .append(esc(r.name())).append(" — ").append(r.activeJobs()).append(" ta ish, ")
                    .append(r.workersCount()).append(" ta mutaxassis</a></li>");
        }
        ssr.append("</ul></section>");

        if (!snap.latestJobs().isEmpty()) {
            ssr.append("<section><h2>So'nggi faol ish e'lonlari</h2><ul>");
            for (SeoService.SeoJobCard j : snap.latestJobs()) {
                ssr.append("<li><a href=\"/ish/").append(j.id()).append("\">")
                        .append(esc(j.title())).append(" — ").append(esc(j.regionName()))
                        .append(" · ").append(esc(j.paymentFormatted())).append("</a></li>");
            }
            ssr.append("</ul></section>");
        }
        ssr.append("</main></div></div>");

        String out = baseHtml.replace("<div id=\"root\"></div>", ssr.toString());
        String faqJsonLd = buildHomeFaqJsonLd(siteRoot);
        if (!out.contains("\"FAQPage\"")) {
            out = out.replace("</head>", faqJsonLd + "\n  </head>");
        }
        return out;
    }

    public static String renderCatalogPage(SeoService.SeoCatalogPage page, String siteRoot) {
        String botUrl = "https://t.me/" + esc(page.botUsername());
        StringBuilder breadcrumbs = new StringBuilder();
        breadcrumbs.append("[{\"@type\":\"ListItem\",\"position\":1,\"name\":\"Bosh sahifa\",\"item\":\"").append(jEsc(siteRoot)).append("/\"}");
        int pos = 2;
        if (page.selectedRegion() != null && (page.selectedProfession() != null || page.keywordAlias() != null)) {
            breadcrumbs.append(",{\"@type\":\"ListItem\",\"position\":").append(pos++).append(",\"name\":\"")
                    .append(jEsc(page.selectedRegion().name())).append("\",\"item\":\"").append(jEsc(siteRoot))
                    .append("/hudud/").append(jEsc(page.selectedRegion().slug())).append("\"}");
        }
        breadcrumbs.append(",{\"@type\":\"ListItem\",\"position\":").append(pos).append(",\"name\":\"")
                .append(jEsc(page.h1())).append("\",\"item\":\"").append(jEsc(page.canonicalUrl())).append("\"}]");

        StringBuilder itemList = new StringBuilder("[");
        List<SeoService.SeoJobCard> topCards = page.jobs().stream().limit(15).toList();
        for (int i = 0; i < topCards.size(); i++) {
            SeoService.SeoJobCard c = topCards.get(i);
            if (i > 0) itemList.append(',');
            itemList.append("{\"@type\":\"ListItem\",\"position\":").append(i + 1)
                    .append(",\"url\":\"").append(jEsc(siteRoot)).append("/ish/").append(c.id())
                    .append("\",\"name\":\"").append(jEsc(c.title())).append("\"}");
        }
        itemList.append("]");

        String tradeKeyword = page.selectedProfession() != null
                ? page.selectedProfession().name()
                : (page.keywordAlias() != null ? page.keywordAlias().canonicalSlug() : "ishchi, hasharchi, mardikor, usta");

        String faqLd = buildCatalogFaqJsonLd(tradeKeyword,
                page.selectedRegion() != null ? page.selectedRegion().name() : "O'zbekiston");

        String jsonLd = """
                <script type="application/ld+json">
                {
                  "@context": "https://schema.org",
                  "@graph": [
                    {
                      "@type": "CollectionPage",
                      "name": "%s",
                      "description": "%s",
                      "url": "%s",
                      "inLanguage": "uz"
                    },
                    {
                      "@type": "BreadcrumbList",
                      "itemListElement": %s
                    },
                    {
                      "@type": "ItemList",
                      "numberOfItems": %d,
                      "itemListElement": %s
                    }
                  ]
                }
                </script>
                %s
                """.formatted(
                jEsc(page.title()),
                jEsc(page.metaDescription()),
                jEsc(page.canonicalUrl()),
                breadcrumbs,
                topCards.size(),
                itemList,
                faqLd
        );

        StringBuilder body = new StringBuilder(8192);
        body.append(renderHeader(botUrl));
        body.append("<main class=\"wrap\">");

        // Breadcrumb UI
        body.append("<nav class=\"crumbs\" aria-label=\"Navigatsiya\">");
        body.append("<a href=\"/\">Bosh sahifa</a> <span>/</span> ");
        body.append("<a href=\"/vakansiyalar\">Vakansiyalar</a>");
        if (page.selectedRegion() != null) {
            body.append(" <span>/</span> <a href=\"/hudud/").append(esc(page.selectedRegion().slug())).append("\">")
                    .append(esc(page.selectedRegion().shortName())).append("</a>");
        }
        if (page.selectedProfession() != null || page.keywordAlias() != null) {
            String label = page.keywordAlias() != null
                    ? capitalize(page.keywordAlias().canonicalSlug())
                    : page.selectedProfession().name();
            body.append(" <span>/</span> <strong>").append(esc(label)).append("</strong>");
        }
        body.append("</nav>");

        // Hero summary block
        body.append("<section class=\"hero-card\">");
        body.append("<div class=\"badge-row\">");
        body.append("<span class=\"pill pill-blue\">").append(page.totalMatchingJobs()).append(" ta faol e'lon</span>");
        body.append("<span class=\"pill pill-green\">").append(page.regionWorkersCount()).append(" ta ro'yxatdan o'tgan mutaxassis</span>");
        if (page.selectedRegion() == null) {
            body.append("<span class=\"pill\">O'zbekiston · 14 hudud</span>");
        }
        body.append("</div>");
        body.append("<h1>").append(esc(page.h1())).append("</h1>");
        body.append("<p class=\"lead\">").append(esc(page.leadText())).append("</p>");

        // Live Search form on web
        body.append("<form class=\"search-bar\" method=\"get\" action=\"/vakansiyalar\">");
        body.append("<input type=\"search\" name=\"q\" value=\"").append(esc(page.queryText() != null ? page.queryText() : ""))
                .append("\" placeholder=\"Ish, hasharchi, mardikor, santexnik, elektrik qidirish...\" aria-label=\"Qidiruv\" />");
        body.append("<button type=\"submit\">Qidirish</button>");
        body.append("</form>");

        body.append("<div class=\"cta-row\">");
        body.append("<a class=\"btn btn-primary\" href=\"").append(PLAY_STORE_URL).append("\" rel=\"noopener\">Android ilovani yuklab olish</a>");
        body.append("<a class=\"btn btn-outline\" href=\"").append(botUrl).append("\" rel=\"noopener\">Telegram bot orqali e'lon berish</a>");
        body.append("</div>");

        if (page.priceRange() != null) {
            body.append("<div class=\"salary-box\">");
            body.append("<strong>Bozordagi real to'lov ko'rsatkichi</strong> (oxirgi ").append(page.priceRange().sampleCount()).append(" ta e'lon asosida): ");
            body.append("<span>Min: <b>").append(esc(page.priceRange().minFormatted())).append(" so'm</b></span> · ");
            body.append("<span>O'rtacha (mediana): <b>").append(esc(page.priceRange().medianFormatted())).append(" so'm</b></span> · ");
            body.append("<span>Maksimal: <b>").append(esc(page.priceRange().maxFormatted())).append(" so'm</b> (").append(esc(page.priceRange().unitLabel())).append(")</span>");
            body.append("</div>");
        }
        body.append("</section>");

        // Active Jobs Grid
        body.append("<section class=\"sec\">");
        body.append("<div class=\"sec-head\"><h2>So'nggi faol buyurtmalar va vakansiyalar</h2>");
        body.append("<a href=\"/vakansiyalar\" class=\"link-more\">Barchasini ko'rish →</a></div>");

        if (page.jobs().isEmpty()) {
            body.append("<div class=\"empty-card\">");
            body.append("<h3>Hozircha bu bo'limda ochiq e'lonlar kam</h3>");
            body.append("<p>Ishchi ilovasi yoki @").append(esc(page.botUsername()))
                    .append(" Telegram botida bir necha soniyada bepul buyurtma joylashtiring — yaqin atrofdagi ustalar va ishchilar darhol ko'radi.</p>");
            body.append("<div class=\"cta-row\"><a class=\"btn btn-primary\" href=\"").append(PLAY_STORE_URL).append("\">Buyurtma joylashtirish</a></div>");
            body.append("</div>");
        } else {
            body.append("<div class=\"jobs-grid\">");
            for (SeoService.SeoJobCard job : page.jobs()) {
                body.append("<article class=\"job-card\">");
                body.append("<div class=\"job-top\">");
                body.append("<a class=\"tag\" href=\"/kasb/").append(esc(job.professionSlug())).append("\">")
                        .append(esc(job.professionName())).append("</a>");
                if (job.urgent()) {
                    body.append("<span class=\"tag tag-urgent\">Shoshilinch</span>");
                } else {
                    body.append("<span class=\"tag tag-soft\">").append(esc(job.jobTypeLabel())).append("</span>");
                }
                body.append("</div>");
                body.append("<h3><a href=\"/ish/").append(job.id()).append("\">").append(esc(job.title())).append("</a></h3>");
                body.append("<p class=\"job-desc\">").append(esc(job.descriptionSnippet())).append("</p>");
                body.append("<div class=\"job-meta\">");
                body.append("<span class=\"price\">").append(esc(job.paymentFormatted())).append("</span>");
                body.append("<span class=\"loc\">").append(esc(job.regionName()));
                if (job.districtName() != null && !job.districtName().isBlank()) {
                    body.append(", ").append(esc(job.districtName()));
                }
                body.append("</span></div>");
                body.append("<div class=\"job-foot\">");
                body.append("<span>").append(job.workersNeeded() != null ? job.workersNeeded() : 1).append(" nafar ishchi kerak</span>");
                body.append("<a class=\"job-link\" href=\"/ish/").append(job.id()).append("\">Batafsil →</a>");
                body.append("</div>");
                body.append("</article>");
            }
            body.append("</div>");
        }
        body.append("</section>");

        // Region x Profession cross links
        if (page.selectedRegion() != null) {
            body.append("<section class=\"sec\"><h2>").append(esc(page.selectedRegion().shortName()))
                    .append(" bo'yicha mashhur kasblar va xizmatlar</h2><div class=\"chip-cloud\">");
            for (SeoSlugUtils.KeywordAlias a : SeoSlugUtils.KEYWORD_ALIASES) {
                body.append("<a class=\"chip chip-accent\" href=\"/hudud/").append(esc(page.selectedRegion().slug()))
                        .append("/").append(esc(a.canonicalSlug())).append("\">")
                        .append(esc(page.selectedRegion().shortName())).append(" ").append(esc(a.canonicalSlug())).append("</a>");
            }
            for (SeoService.SeoProfessionLink p : page.allProfessions()) {
                body.append("<a class=\"chip\" href=\"/hudud/").append(esc(page.selectedRegion().slug()))
                        .append("/").append(esc(p.slug())).append("\">")
                        .append(esc(p.name())).append("</a>");
            }
            body.append("</div></section>");

            if (!page.districts().isEmpty()) {
                body.append("<section class=\"sec\"><h2>").append(esc(page.selectedRegion().name()))
                        .append(" tuman va shaharlari</h2><p class=\"muted\">Ishchi ilovasida ushbu hududlarning har birida ishchi, hasharchi, mardikor va ustalarni tuman bo'yicha qidirish mumkin:</p><div class=\"chip-cloud\">");
                for (District d : page.districts()) {
                    body.append("<span class=\"chip chip-plain\">").append(esc(d.getName())).append("</span>");
                }
                body.append("</div></section>");
            }
        } else {
            String kSlug = page.keywordAlias() != null
                    ? page.keywordAlias().canonicalSlug()
                    : (page.selectedProfession() != null ? page.selectedProfession().slug() : null);
            body.append("<section class=\"sec\"><h2>Hududlar bo'yicha qidiruv</h2><div class=\"chip-cloud\">");
            for (SeoService.SeoRegionLink r : page.allRegions()) {
                String href = kSlug != null
                        ? "/hudud/" + r.slug() + "/" + kSlug
                        : "/hudud/" + r.slug();
                body.append("<a class=\"chip\" href=\"").append(esc(href)).append("\">")
                        .append(esc(r.name())).append(" (").append(r.activeJobs()).append(")</a>");
            }
            body.append("</div></section>");
        }

        // All Professions Directory Links
        body.append("<section class=\"sec\"><h2>Barcha kasb va mutaxassisliklar</h2><div class=\"chip-cloud\">");
        for (SeoSlugUtils.KeywordAlias a : SeoSlugUtils.KEYWORD_ALIASES) {
            body.append("<a class=\"chip chip-accent\" href=\"/kasb/").append(esc(a.canonicalSlug())).append("\">")
                    .append(esc(capitalize(a.canonicalSlug()))).append("</a>");
        }
        for (SeoService.SeoProfessionLink p : page.allProfessions()) {
            body.append("<a class=\"chip\" href=\"/kasb/").append(esc(p.slug())).append("\">")
                    .append(esc(p.name())).append("</a>");
        }
        body.append("</div></section>");

        // Rich SEO FAQ Section
        body.append(renderFaqSection(tradeKeyword,
                page.selectedRegion() != null ? page.selectedRegion().name() : "O'zbekiston"));

        body.append("</main>");
        body.append(renderFooter(botUrl));

        return wrapDocument(page.title(), page.metaDescription(), page.metaKeywords(), page.canonicalUrl(),
                jsonLd, body.toString(), false);
    }

    public static String renderJobDetailPage(SeoService.SeoJobCard job, List<SeoService.SeoRegionLink> regions,
                                             String botUsername, String siteRoot) {
        String botUrl = "https://t.me/" + esc(botUsername);
        String canonical = siteRoot + "/ish/" + job.id();
        String title = job.title() + " — " + job.regionName() + " | Ishchi";
        String metaDesc = job.professionName() + " · " + job.paymentFormatted() + " · " + job.regionName()
                + (job.districtName().isBlank() ? "" : ", " + job.districtName())
                + ". " + job.descriptionSnippet();
        String keywords = job.professionName().toLowerCase() + ", " + SeoSlugUtils.regionShortName(job.regionName()).toLowerCase()
                + " ish, vakansiya, ish bor, kunlik ish, usta, ishchi";

        String empType = switch (job.jobType() != null ? job.jobType() : uz.ishchi.app.common.JobType.DAILY) {
            case PERMANENT -> "FULL_TIME";
            case TEMPORARY -> "TEMPORARY";
            case DAILY -> "CONTRACTOR";
        };
        String unitText = job.paymentType() == PaymentType.DAILY_RATE ? "DAY" : "HOUR";
        String datePosted = (job.createdAt() != null ? job.createdAt() : Instant.now()).toString();
        String validThrough = (job.expiresAt() != null
                ? job.expiresAt()
                : (job.createdAt() != null ? job.createdAt() : Instant.now()).plus(30, ChronoUnit.DAYS)).toString();

        boolean hasPositiveSalary = job.rawPayment() != null && job.rawPayment().compareTo(java.math.BigDecimal.ZERO) > 0;
        String salaryJsonLd = hasPositiveSalary ? """
                      ,
                      "baseSalary": {
                        "@type": "MonetaryAmount",
                        "currency": "UZS",
                        "value": {
                          "@type": "QuantitativeValue",
                          "value": %s,
                          "unitText": "%s"
                        }
                      }""" .formatted(job.rawPayment().toPlainString(), unitText) : "";

        String jsonLd = """
                <script type="application/ld+json">
                {
                  "@context": "https://schema.org",
                  "@graph": [
                    {
                      "@type": "BreadcrumbList",
                      "itemListElement": [
                        {"@type": "ListItem", "position": 1, "name": "Bosh sahifa", "item": "%s/"},
                        {"@type": "ListItem", "position": 2, "name": "Vakansiyalar", "item": "%s/vakansiyalar"},
                        {"@type": "ListItem", "position": 3, "name": "%s", "item": "%s/kasb/%s"},
                        {"@type": "ListItem", "position": 4, "name": "%s", "item": "%s"}
                      ]
                    },
                    {
                      "@type": "JobPosting",
                      "title": "%s",
                      "description": "%s",
                      "datePosted": "%s",
                      "validThrough": "%s",
                      "employmentType": "%s",
                      "hiringOrganization": {
                        "@type": "Organization",
                        "name": "%s",
                        "sameAs": "%s/"
                      },
                      "jobLocation": {
                        "@type": "Place",
                        "address": {
                          "@type": "PostalAddress",
                          "addressCountry": "UZ",
                          "addressRegion": "%s",
                          "addressLocality": "%s"
                        }
                      }%s
                    }
                  ]
                }
                </script>
                """.formatted(
                jEsc(siteRoot), jEsc(siteRoot),
                jEsc(job.professionName()), jEsc(siteRoot), jEsc(job.professionSlug()),
                jEsc(job.title()), jEsc(canonical),
                jEsc(job.title()),
                jEsc(job.fullDescription()),
                jEsc(datePosted),
                jEsc(validThrough),
                empType,
                jEsc(job.employerFirstName() + " (Ishchi platformasi)"),
                jEsc(siteRoot),
                jEsc(job.regionName()),
                jEsc(job.districtName().isBlank() ? job.regionName() : job.districtName()),
                salaryJsonLd
        );

        StringBuilder body = new StringBuilder(4096);
        body.append(renderHeader(botUrl));
        body.append("<main class=\"wrap\">");
        body.append("<nav class=\"crumbs\" aria-label=\"Navigatsiya\">");
        body.append("<a href=\"/\">Bosh sahifa</a> <span>/</span> ");
        body.append("<a href=\"/vakansiyalar\">Vakansiyalar</a> <span>/</span> ");
        body.append("<a href=\"/kasb/").append(esc(job.professionSlug())).append("\">").append(esc(job.professionName())).append("</a>");
        body.append(" <span>/</span> <strong>E'lon #").append(job.id()).append("</strong></nav>");

        body.append("<article class=\"hero-card\">");
        body.append("<div class=\"badge-row\">");
        body.append("<a class=\"pill pill-blue\" href=\"/kasb/").append(esc(job.professionSlug())).append("\">")
                .append(esc(job.professionName())).append("</a>");
        body.append("<span class=\"pill\">").append(esc(job.jobTypeLabel())).append("</span>");
        if (job.urgent()) body.append("<span class=\"pill pill-urgent\">Shoshilinch</span>");
        body.append("</div>");
        body.append("<h1>").append(esc(job.title())).append("</h1>");
        body.append("<div class=\"salary-box\">To'lov: <b>").append(esc(job.paymentFormatted())).append("</b> · Hudud: <b>")
                .append(esc(job.regionName())).append(job.districtName().isBlank() ? "" : ", " + esc(job.districtName()))
                .append("</b> · Kerakli ishchilar: <b>").append(job.workersNeeded() != null ? job.workersNeeded() : 1)
                .append(" nafar</b></div>");
        body.append("<h2>Ish tavsifi va talablar</h2>");
        body.append("<p class=\"lead\" style=\"white-space:pre-line\">").append(esc(job.fullDescription())).append("</p>");
        body.append("<p class=\"muted\">Buyurtmachi: ").append(esc(job.employerFirstName()));
        if (job.createdAt() != null) {
            body.append(" · Joylangan sana: ").append(DATE_UZ_FMT.format(job.createdAt()));
        }
        body.append("</p>");

        body.append("<div class=\"cta-row\">");
        body.append("<a class=\"btn btn-primary\" href=\"").append(PLAY_STORE_URL).append("\" rel=\"noopener\">Ilova orqali ariza berish / bog'lanish</a>");
        body.append("<a class=\"btn btn-outline\" href=\"").append(botUrl).append("\" rel=\"noopener\">Telegram botda ochish</a>");
        body.append("</div>");
        body.append("<p class=\"muted\" style=\"margin-top:12px\">Xavfsizlik va maxfiylik sababli buyurtmachining telefon raqami faqat Ishchi mobil ilovasi yoki Telegram boti ichida ko'rsatiladi.</p>");
        body.append("</article>");

        body.append("<section class=\"sec\"><h2>Shu hudud va boshqa viloyatlardagi ishlar</h2><div class=\"chip-cloud\">");
        body.append("<a class=\"chip chip-accent\" href=\"/hudud/").append(esc(job.regionSlug())).append("/")
                .append(esc(job.professionSlug())).append("\">").append(esc(job.regionName())).append(" · ")
                .append(esc(job.professionName())).append("</a>");
        for (SeoService.SeoRegionLink r : regions) {
            body.append("<a class=\"chip\" href=\"/hudud/").append(esc(r.slug())).append("\">")
                    .append(esc(r.name())).append("</a>");
        }
        body.append("</div></section>");
        body.append("</main>");
        body.append(renderFooter(botUrl));

        return wrapDocument(title, metaDesc, keywords, canonical, jsonLd, body.toString(), false);
    }

    public static String renderNotFoundPage(String canonicalUrl, String botUsername) {
        String botUrl = "https://t.me/" + esc(botUsername);
        StringBuilder body = new StringBuilder();
        body.append(renderHeader(botUrl));
        body.append("<main class=\"wrap\"><section class=\"hero-card\">");
        body.append("<h1>Sahifa yoki e'lon topilmadi</h1>");
        body.append("<p class=\"lead\">Ushbu e'lon yopilgan bo'lishi yoki manzil noto'g'ri kiritilgan bo'lishi mumkin. Barcha faol ish va ustalarni quyidan ko'ring.</p>");
        body.append("<div class=\"cta-row\">");
        body.append("<a class=\"btn btn-primary\" href=\"/vakansiyalar\">Faol vakansiyalarni ko'rish</a>");
        body.append("<a class=\"btn btn-outline\" href=\"/kasb/hasharchi\">Hasharchi va mardikorlar</a>");
        body.append("</div></section></main>");
        body.append(renderFooter(botUrl));
        return wrapDocument("Sahifa topilmadi | Ishchi", "Ishchi — O'zbekistonda ish va usta topish platformasi",
                "ishchi, vakansiya", canonicalUrl, "", body.toString(), true);
    }

    private static String renderHeader(String botUrl) {
        return """
                <header class="site-header">
                  <div class="wrap head-inner">
                    <a class="brand" href="/">
                      <img src="/assets/brand/logo.png" alt="Ishchi logotipi" width="36" height="36" />
                      <span>Ishchi</span>
                    </a>
                    <nav class="head-nav" aria-label="Asosiy menyu">
                      <a href="/vakansiyalar">Vakansiyalar</a>
                      <a href="/kasb/hasharchi">Hasharchi</a>
                      <a href="/kasb/mardikor">Mardikor</a>
                      <a href="/kasb/santexnik">Santexnik</a>
                      <a href="/kasb/elektrik">Elektrik</a>
                      <a href="/xodimlar">Xodimlar</a>
                    </nav>
                    <a class="btn-mini" href="%s" rel="noopener">Ilovani yuklash</a>
                  </div>
                </header>
                """.formatted(PLAY_STORE_URL);
    }

    private static String renderFooter(String botUrl) {
        return """
                <footer class="site-footer">
                  <div class="wrap foot-grid">
                    <div>
                      <strong>Ishchi — uzbishchi.uz</strong>
                      <p>O'zbekiston bo'ylab ishchi, hasharchi, mardikor, vakansiya, xodim, santexnik, elektrik va qurilish ustalarini vositachisiz bog'laydigan platforma.</p>
                    </div>
                    <div>
                      <strong>Katalog</strong>
                      <ul>
                        <li><a href="/vakansiyalar">Barcha vakansiyalar va ish bor</a></li>
                        <li><a href="/ustalar">Ustalar va mutaxassislar</a></li>
                        <li><a href="/xodimlar">Xodimlar va hodimlar</a></li>
                        <li><a href="/kasb/hasharchi">Hasharchi va kunlik yordamchi</a></li>
                        <li><a href="/kasb/mardikor">Mardikor va kunlik ishchi</a></li>
                      </ul>
                    </div>
                    <div>
                      <strong>Mashhur sohalar va hududlar</strong>
                      <ul>
                        <li><a href="/kasb/santexnik">Santexnik xizmati</a></li>
                        <li><a href="/kasb/elektrik">Elektrik ustasi</a></li>
                        <li><a href="/kasb/quruvchi">Quruvchi ustalar</a></li>
                        <li><a href="/hudud/toshkent-shahri">Toshkentda ish va ustalar</a></li>
                        <li><a href="%s" rel="noopener">Telegram bot</a> · <a href="/privacy.html">Maxfiylik</a></li>
                      </ul>
                    </div>
                  </div>
                </footer>
                """.formatted(botUrl);
    }

    private static String renderFaqSection(String tradeLabel, String regionLabel) {
        return """
                <section class="sec">
                  <h2>Ko'p so'raladigan savollar (%s — %s)</h2>
                  <div class="faq-list">
                    <details open>
                      <summary>%s bo'yicha ishchi yoki usta topish pullikmi?</summary>
                      <p>Yo'q, Ishchi ilovasi va Telegram boti orqali e'lon joylashtirish, hasharchi, mardikor, xodim yoki malakali usta topish va bog'lanish vositachisiz hamda asosiy funksiyalari bepul.</p>
                    </details>
                    <details>
                      <summary>%s hududida qancha vaqtda ishchi yoki buyurtma topiladi?</summary>
                      <p>Shoshilinch va kunlik buyurtmalarga odatda bir necha daqiqada yaqin atrofdagi faol ustalar va kunlik ishchilar javob berishadi.</p>
                    </details>
                    <details>
                      <summary>Qanday qilib telefon raqam orqali ro'yxatdan o'taman?</summary>
                      <p>Google Play'dan Ishchi ilovasini yuklab oling yoki @Uzbishchi_bot Telegram boti orqali tasdiqlash kodini bepul oling.</p>
                    </details>
                  </div>
                </section>
                """.formatted(esc(tradeLabel), esc(regionLabel), esc(capitalize(tradeLabel)), esc(regionLabel));
    }

    private static String buildCatalogFaqJsonLd(String tradeLabel, String regionLabel) {
        return """
                <script type="application/ld+json">
                {
                  "@context": "https://schema.org",
                  "@type": "FAQPage",
                  "mainEntity": [
                    {
                      "@type": "Question",
                      "name": "%s bo'yicha ishchi yoki usta topish pullikmi?",
                      "acceptedAnswer": {
                        "@type": "Answer",
                        "text": "Ishchi ilovasi va Telegram botida e'lon berish va usta, hasharchi, mardikor hamda xodimlar bilan vositachisiz bog'lanish imkoniyati mavjud."
                      }
                    },
                    {
                      "@type": "Question",
                      "name": "%s hududida qanday ishlar va ustalar bor?",
                      "acceptedAnswer": {
                        "@type": "Answer",
                        "text": "Kunlik ishlar, hasharchi, mardikor, santexnik, elektrik, qurilish ustalari, yuk tashish va doimiy vakansiyalar mavjud."
                      }
                    }
                  ]
                }
                </script>
                """.formatted(jEsc(capitalize(tradeLabel)), jEsc(regionLabel));
    }

    private static String buildHomeFaqJsonLd(String siteRoot) {
        return """
                <script type="application/ld+json">
                {
                  "@context": "https://schema.org",
                  "@type": "FAQPage",
                  "mainEntity": [
                    {
                      "@type": "Question",
                      "name": "Ishchi platformasida hasharchi, mardikor, santexnik yoki elektrik topish mumkinmi?",
                      "acceptedAnswer": {
                        "@type": "Answer",
                        "text": "Ha, O'zbekistonning barcha 14 viloyatida hasharchi, mardikor, kunlik ishchi, santexnik, elektrik, quruvchi va doimiy xodimlarni vositachisiz topishingiz mumkin."
                      }
                    },
                    {
                      "@type": "Question",
                      "name": "Ish bor va vakansiyalar qanday joylashtiriladi?",
                      "acceptedAnswer": {
                        "@type": "Answer",
                        "text": "Ishchi mobil ilovasi yoki Telegram boti orqali 1 daqiqada e'lon joylashtirishingiz mumkin. Batafsil: %s/vakansiyalar"
                      }
                    }
                  ]
                }
                </script>
                """.formatted(jEsc(siteRoot));
    }

    private static String wrapDocument(String title, String description, String keywords, String canonicalUrl,
                                       String jsonLd, String bodyHtml, boolean noindex) {
        String robots = noindex ? "noindex, follow" : "index, follow, max-image-preview:large, max-snippet:-1";
        return """
                <!doctype html>
                <html lang="uz">
                <head>
                  <meta charset="UTF-8" />
                  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
                  <link rel="icon" type="image/png" href="/assets/brand/logo.png" />
                  <title>%s</title>
                  <meta name="description" content="%s" />
                  <meta name="keywords" content="%s" />
                  <meta name="robots" content="%s" />
                  <meta name="google-site-verification" content="el7P9zzo-GK6fVJlqUbus8tY4zlSX93QpI66ukQH07E" />
                  <link rel="canonical" href="%s" />
                  <meta name="geo.region" content="UZ" />
                  <meta name="geo.placename" content="Uzbekistan" />
                  <meta property="og:type" content="website" />
                  <meta property="og:site_name" content="Ishchi" />
                  <meta property="og:locale" content="uz_UZ" />
                  <meta property="og:title" content="%s" />
                  <meta property="og:description" content="%s" />
                  <meta property="og:url" content="%s" />
                  <meta property="og:image" content="https://uzbishchi.uz/assets/brand/logo.png" />
                  <meta name="twitter:card" content="summary_large_image" />
                  <meta name="twitter:title" content="%s" />
                  <meta name="twitter:description" content="%s" />
                  %s
                  <style>
                    *{box-sizing:border-box}
                    body{margin:0;font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif;background:#f8fafc;color:#0f172a;line-height:1.55}
                    a{color:#0b4dbb;text-decoration:none}
                    a:hover{text-decoration:underline}
                    .wrap{max-width:1120px;margin:0 auto;padding:0 18px}
                    .site-header{position:sticky;top:0;z-index:40;background:rgba(255,255,255,.92);backdrop-filter:blur(10px);border-bottom:1px solid #e2e8f0}
                    .head-inner{display:flex;align-items:center;justify-content:space-between;gap:16px;min-height:66px;flex-wrap:wrap;padding-top:8px;padding-bottom:8px}
                    .brand{display:flex;align-items:center;gap:10px;font-weight:800;font-size:19px;color:#0f172a}
                    .brand:hover{text-decoration:none}
                    .head-nav{display:flex;gap:16px;flex-wrap:wrap;font-size:14px;font-weight:600}
                    .head-nav a{color:#334155}
                    .btn-mini{background:#0f172a;color:#fff;padding:9px 16px;border-radius:999px;font-size:13px;font-weight:700}
                    .btn-mini:hover{background:#0b4dbb;text-decoration:none}
                    .crumbs{display:flex;flex-wrap:wrap;gap:6px;padding:18px 0 8px;font-size:13px;color:#64748b}
                    .hero-card{background:#fff;border:1px solid #e2e8f0;border-radius:22px;padding:26px;margin:8px 0 24px;box-shadow:0 8px 24px rgba(15,23,42,.04)}
                    .badge-row{display:flex;flex-wrap:wrap;gap:8px;margin-bottom:12px}
                    .pill{background:#f1f5f9;color:#334155;padding:5px 12px;border-radius:999px;font-size:12.5px;font-weight:700}
                    .pill-blue{background:#e0ecff;color:#0b4dbb}
                    .pill-green{background:#dcfce7;color:#15803d}
                    .pill-urgent{background:#fee2e2;color:#b91c1c}
                    h1{margin:0 0 10px;font-size:clamp(1.5rem,3vw,2.2rem);line-height:1.2;color:#0f172a}
                    h2{margin:0 0 14px;font-size:1.3rem;color:#0f172a}
                    .lead{margin:0 0 16px;color:#334155;font-size:15.5px;max-width:820px}
                    .search-bar{display:flex;gap:10px;margin:16px 0;max-width:680px;flex-wrap:wrap}
                    .search-bar input{flex:1;min-width:220px;padding:12px 15px;border:1px solid #cbd5e1;border-radius:12px;font-size:14.5px}
                    .search-bar button{padding:12px 22px;border:none;border-radius:12px;background:#0b4dbb;color:#fff;font-weight:700;cursor:pointer}
                    .cta-row{display:flex;flex-wrap:wrap;gap:10px;margin-top:14px}
                    .btn{display:inline-block;padding:11px 20px;border-radius:999px;font-weight:700;font-size:14px}
                    .btn:hover{text-decoration:none}
                    .btn-primary{background:#0b4dbb;color:#fff}
                    .btn-outline{border:1px solid #cbd5e1;color:#0f172a;background:#fff}
                    .salary-box{margin-top:16px;padding:12px 16px;background:#f0f7ff;border:1px solid #bfdbfe;border-radius:14px;font-size:14px;color:#1e3a8a}
                    .sec{margin:26px 0}
                    .sec-head{display:flex;align-items:center;justify-content:space-between;gap:12px;margin-bottom:14px}
                    .link-more{font-size:14px;font-weight:700}
                    .jobs-grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(290px,1fr));gap:14px}
                    .job-card{background:#fff;border:1px solid #e2e8f0;border-radius:18px;padding:18px;display:flex;flex-direction:column;gap:8px}
                    .job-card h3{margin:2px 0;font-size:16.5px;line-height:1.3}
                    .job-card h3 a{color:#0f172a}
                    .job-top{display:flex;justify-content:space-between;gap:8px;align-items:center}
                    .tag{font-size:12px;font-weight:700;background:#eff6ff;color:#0b4dbb;padding:3px 9px;border-radius:999px}
                    .tag-soft{background:#f1f5f9;color:#475569}
                    .tag-urgent{background:#fef2f2;color:#dc2626}
                    .job-desc{margin:0;color:#475569;font-size:13.5px;flex:1}
                    .job-meta{display:flex;flex-direction:column;gap:2px;font-size:13.5px}
                    .price{font-weight:800;color:#0b4dbb;font-size:15px}
                    .loc{color:#64748b}
                    .job-foot{display:flex;justify-content:space-between;align-items:center;padding-top:10px;border-top:1px solid #f1f5f9;font-size:12.5px;color:#64748b}
                    .job-link{font-weight:700}
                    .empty-card{background:#fff;border:1px dashed #cbd5e1;border-radius:18px;padding:24px}
                    .chip-cloud{display:flex;flex-wrap:wrap;gap:8px}
                    .chip{background:#fff;border:1px solid #e2e8f0;color:#1e293b;padding:8px 13px;border-radius:999px;font-size:13.5px;font-weight:600}
                    .chip:hover{border-color:#0b4dbb;color:#0b4dbb;text-decoration:none}
                    .chip-accent{background:#eff6ff;border-color:#bfdbfe;color:#0b4dbb}
                    .chip-plain{background:#f1f5f9;border-color:transparent;color:#475569}
                    .faq-list details{background:#fff;border:1px solid #e2e8f0;border-radius:14px;padding:14px 18px;margin-bottom:10px}
                    .faq-list summary{font-weight:700;cursor:pointer}
                    .faq-list p{margin:8px 0 0;color:#475569;font-size:14.5px}
                    .muted{color:#64748b;font-size:13.5px}
                    .site-footer{margin-top:42px;background:#0f172a;color:#94a3b8;padding:34px 0}
                    .site-footer strong{color:#fff;display:block;margin-bottom:10px}
                    .site-footer ul{list-style:none;padding:0;margin:0}
                    .site-footer li{margin-bottom:6px;font-size:14px}
                    .site-footer a{color:#cbd5e1}
                    .foot-grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(220px,1fr));gap:24px}
                  </style>
                </head>
                <body>
                %s
                </body>
                </html>
                """.formatted(
                esc(title),
                esc(description),
                esc(keywords),
                robots,
                esc(canonicalUrl),
                esc(title),
                esc(description),
                esc(canonicalUrl),
                esc(title),
                esc(description),
                jsonLd != null ? jsonLd : "",
                bodyHtml
        );
    }

    private static String esc(String s) {
        return s == null ? "" : HtmlUtils.htmlEscape(s);
    }

    private static String jEsc(String s) {
        if (s == null) return "";
        StringBuilder sb = new StringBuilder(s.length() + 8);
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            switch (c) {
                case '"' -> sb.append("\\\"");
                case '\\' -> sb.append("\\\\");
                case '\n' -> sb.append("\\n");
                case '\r' -> sb.append("\\r");
                case '\t' -> sb.append("\\t");
                case '<' -> sb.append("\\u003c");
                case '>' -> sb.append("\\u003e");
                default -> sb.append(c);
            }
        }
        return sb.toString();
    }

    private static String capitalize(String s) {
        if (s == null || s.isEmpty()) return "";
        return Character.toUpperCase(s.charAt(0)) + s.substring(1);
    }
}
