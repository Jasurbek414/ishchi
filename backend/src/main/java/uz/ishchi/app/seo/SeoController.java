package uz.ishchi.app.seo;

import lombok.RequiredArgsConstructor;
import org.springframework.core.io.ClassPathResource;
import org.springframework.http.CacheControl;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.util.StreamUtils;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.nio.charset.StandardCharsets;
import java.time.Duration;

@RestController
@RequiredArgsConstructor
public class SeoController {

    private final SeoService seoService;

    @GetMapping(value = "/", produces = MediaType.TEXT_HTML_VALUE)
    public ResponseEntity<String> home() {
        String baseHtml = readStaticIndex();
        if (baseHtml == null) {
            var page = seoService.getJobsCatalogPage(
                    null, null, null, "/",
                    "Ishchi — O'zbekistonda ish, hasharchi, mardikor, vakansiya va usta topish | uzbishchi.uz",
                    "O'zbekiston bo'ylab ishchi, hasharchi, mardikor, vakansiya, xodim, santexnik, elektrik va ustalar platformasi.",
                    "ishchi, hasharchi, mardikor, vakansiya, xodim, hodim, ish bor, santexnik, elektrik, usta",
                    "O'zbekistonda ish, hasharchi, mardikor, vakansiya va ustalar"
            );
            return ResponseEntity.ok()
                    .contentType(new MediaType(MediaType.TEXT_HTML, StandardCharsets.UTF_8))
                    .body(SeoHtmlRenderer.renderCatalogPage(page, seoService.canonicalSiteRoot()));
        }
        try {
            var snap = seoService.getHomeSnapshot();
            String enriched = SeoHtmlRenderer.injectHomeSeoFallback(baseHtml, snap, seoService.canonicalSiteRoot());
            return ResponseEntity.ok()
                    .contentType(new MediaType(MediaType.TEXT_HTML, StandardCharsets.UTF_8))
                    .cacheControl(CacheControl.maxAge(Duration.ofMinutes(2)).cachePublic())
                    .body(enriched);
        } catch (Exception ignored) {
            return ResponseEntity.ok()
                    .contentType(new MediaType(MediaType.TEXT_HTML, StandardCharsets.UTF_8))
                    .body(baseHtml);
        }
    }

    @GetMapping(value = {"/vakansiyalar", "/ish-bor"}, produces = MediaType.TEXT_HTML_VALUE)
    public ResponseEntity<String> jobsDirectory(@RequestParam(required = false) String q) {
        String title = (q != null && !q.isBlank())
                ? q.trim() + " — ish bor, vakansiya va ustalar | Ishchi"
                : "Vakansiyalar va ish bor O'zbekiston — kunlik ish, hasharchi, mardikor, santexnik, elektrik | Ishchi";
        String desc = "O'zbekiston bo'ylab bugungi faol vakansiyalar va ish bor e'lonlari: kunlik ishchi, hasharchi, mardikor, xodim, santexnik, elektrik, quruvchi va boshqa sohalar.";
        String keywords = "vakansiya, ish bor, kunlik ish, ishchi kerak, hasharchi, mardikor, xodim, hodim, santexnik, elektrik, toshkent ish";
        String h1 = (q != null && !q.isBlank())
                ? "«" + q.trim() + "» bo'yicha faol ishlar va vakansiyalar"
                : "Vakansiyalar va ish bor — O'zbekiston bo'ylab faol e'lonlar";
        var page = seoService.getJobsCatalogPage(q, null, null, "/vakansiyalar", title, desc, keywords, h1);
        return htmlOk(SeoHtmlRenderer.renderCatalogPage(page, seoService.canonicalSiteRoot()));
    }

    @GetMapping(value = {"/ustalar", "/xodimlar"}, produces = MediaType.TEXT_HTML_VALUE)
    public ResponseEntity<String> workersAndStaffDirectory() {
        String title = "Ustalar, xodimlar, hasharchi va mardikorlar katalogi — O'zbekiston | Ishchi";
        String desc = "O'zbekistonning 14 viloyatida santexnik, elektrik, quruvchi, hasharchi, mardikor va doimiy xodimlarni (hodimlarni) vositachisiz toping.";
        String keywords = "ustalar, xodim, hodim, xodimlar, ishchi, hasharchi, mardikor, santexnik, elektrik, usta topish";
        String h1 = "Ustalar, mutaxassislar va xodimlar — 14 hudud bo'yicha";
        var page = seoService.getJobsCatalogPage(null, "xodim", null, "/ustalar", title, desc, keywords, h1);
        return htmlOk(SeoHtmlRenderer.renderCatalogPage(page, seoService.canonicalSiteRoot()));
    }

    @GetMapping(value = "/kasb/{slug}", produces = MediaType.TEXT_HTML_VALUE)
    public ResponseEntity<String> professionPage(@PathVariable String slug) {
        var res = seoService.getProfessionPage(slug);
        if (!res.found()) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND)
                    .contentType(new MediaType(MediaType.TEXT_HTML, StandardCharsets.UTF_8))
                    .body(SeoHtmlRenderer.renderNotFoundPage(seoService.canonicalSiteRoot() + "/kasb/" + slug, "Uzbishchi_bot"));
        }
        if (res.redirectCanonicalSlug() != null) {
            return ResponseEntity.status(HttpStatus.MOVED_PERMANENTLY)
                    .header(HttpHeaders.LOCATION, "/kasb/" + res.redirectCanonicalSlug())
                    .build();
        }
        return htmlOk(SeoHtmlRenderer.renderCatalogPage(res.page(), seoService.canonicalSiteRoot()));
    }

    @GetMapping(value = "/hudud/{regionSlug}", produces = MediaType.TEXT_HTML_VALUE)
    public ResponseEntity<String> regionPage(@PathVariable String regionSlug) {
        var res = seoService.getRegionPage(regionSlug);
        if (!res.found()) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND)
                    .contentType(new MediaType(MediaType.TEXT_HTML, StandardCharsets.UTF_8))
                    .body(SeoHtmlRenderer.renderNotFoundPage(seoService.canonicalSiteRoot() + "/hudud/" + regionSlug, "Uzbishchi_bot"));
        }
        if (res.redirectCanonicalSlug() != null) {
            return ResponseEntity.status(HttpStatus.MOVED_PERMANENTLY)
                    .header(HttpHeaders.LOCATION, "/hudud/" + res.redirectCanonicalSlug())
                    .build();
        }
        return htmlOk(SeoHtmlRenderer.renderCatalogPage(res.page(), seoService.canonicalSiteRoot()));
    }

    @GetMapping(value = "/hudud/{regionSlug}/{kasbSlug}", produces = MediaType.TEXT_HTML_VALUE)
    public ResponseEntity<String> regionProfessionPage(@PathVariable String regionSlug, @PathVariable String kasbSlug) {
        var opt = seoService.getRegionProfessionPage(regionSlug, kasbSlug);
        if (opt.isEmpty()) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND)
                    .contentType(new MediaType(MediaType.TEXT_HTML, StandardCharsets.UTF_8))
                    .body(SeoHtmlRenderer.renderNotFoundPage(
                            seoService.canonicalSiteRoot() + "/hudud/" + regionSlug + "/" + kasbSlug,
                            "Uzbishchi_bot"));
        }
        return htmlOk(SeoHtmlRenderer.renderCatalogPage(opt.get(), seoService.canonicalSiteRoot()));
    }

    @GetMapping(value = "/ish/{id}", produces = MediaType.TEXT_HTML_VALUE)
    public ResponseEntity<String> jobDetailPage(@PathVariable Long id) {
        var jobOpt = seoService.getPublicJobById(id);
        if (jobOpt.isEmpty()) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND)
                    .contentType(new MediaType(MediaType.TEXT_HTML, StandardCharsets.UTF_8))
                    .body(SeoHtmlRenderer.renderNotFoundPage(seoService.canonicalSiteRoot() + "/ish/" + id, "Uzbishchi_bot"));
        }
        var home = seoService.getHomeSnapshot();
        String html = SeoHtmlRenderer.renderJobDetailPage(jobOpt.get(), home.regions(), home.botUsername(), seoService.canonicalSiteRoot());
        return htmlOk(html);
    }

    @GetMapping(value = "/sitemap.xml", produces = MediaType.APPLICATION_XML_VALUE)
    public ResponseEntity<String> sitemapXml() {
        return ResponseEntity.ok()
                .contentType(new MediaType(MediaType.APPLICATION_XML, StandardCharsets.UTF_8))
                .cacheControl(CacheControl.maxAge(Duration.ofMinutes(5)).cachePublic())
                .body(seoService.generateSitemapXml());
    }

    private ResponseEntity<String> htmlOk(String html) {
        return ResponseEntity.ok()
                .contentType(new MediaType(MediaType.TEXT_HTML, StandardCharsets.UTF_8))
                .cacheControl(CacheControl.maxAge(Duration.ofMinutes(3)).cachePublic())
                .body(html);
    }

    private String readStaticIndex() {
        try {
            var res = new ClassPathResource("static/index.html");
            if (!res.exists()) return null;
            return StreamUtils.copyToString(res.getInputStream(), StandardCharsets.UTF_8);
        } catch (Exception ignored) {
            return null;
        }
    }
}
