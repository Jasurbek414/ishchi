package uz.ishchi.app.seo;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.mockito.junit.jupiter.MockitoSettings;
import org.mockito.quality.Strictness;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.http.HttpStatus;
import org.springframework.test.util.ReflectionTestUtils;
import uz.ishchi.app.common.JobStatus;
import uz.ishchi.app.common.JobType;
import uz.ishchi.app.common.PaymentType;
import uz.ishchi.app.common.Role;
import uz.ishchi.app.job.Job;
import uz.ishchi.app.job.JobRepository;
import uz.ishchi.app.landing.LandingService;
import uz.ishchi.app.location.District;
import uz.ishchi.app.location.DistrictRepository;
import uz.ishchi.app.location.Region;
import uz.ishchi.app.location.RegionRepository;
import uz.ishchi.app.profession.Profession;
import uz.ishchi.app.profession.ProfessionRepository;
import uz.ishchi.app.profile.EmployerProfile;
import uz.ishchi.app.profile.WorkerProfileRepository;
import uz.ishchi.app.settings.AppSettingsService;
import uz.ishchi.app.settings.dto.AppSettingsResponse;
import uz.ishchi.app.user.User;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
@MockitoSettings(strictness = Strictness.LENIENT)
class SeoServiceAndControllerTest {

    @Mock private JobRepository jobRepository;
    @Mock private ProfessionRepository professionRepository;
    @Mock private RegionRepository regionRepository;
    @Mock private DistrictRepository districtRepository;
    @Mock private WorkerProfileRepository workerProfileRepository;
    @Mock private LandingService landingService;
    @Mock private AppSettingsService appSettingsService;

    private SeoService seoService;
    private SeoController seoController;
    private Job sampleJob;

    @BeforeEach
    void setUp() {
        seoService = new SeoService(
                jobRepository, professionRepository, regionRepository,
                districtRepository, workerProfileRepository, landingService, appSettingsService
        );
        ReflectionTestUtils.setField(seoService, "baseUrl", "https://uzbishchi.uz");
        seoController = new SeoController(seoService);

        Profession santexnik = new Profession();
        ReflectionTestUtils.setField(santexnik, "id", 5L);
        santexnik.setName("Santexnik");
        santexnik.setCategory("Qurilish");
        santexnik.setActive(true);

        Profession kunlik = new Profession();
        ReflectionTestUtils.setField(kunlik, "id", 21L);
        kunlik.setName("Kunlik ishchi");
        kunlik.setCategory("Boshqa");
        kunlik.setActive(true);

        Region toshkent = new Region();
        ReflectionTestUtils.setField(toshkent, "id", 14L);
        toshkent.setName("Toshkent shahri");

        District yunusobod = new District();
        ReflectionTestUtils.setField(yunusobod, "id", 100L);
        yunusobod.setName("Yunusobod tumani");
        yunusobod.setRegion(toshkent);

        User empUser = new User("+998901234567", "hash", Role.EMPLOYER);
        ReflectionTestUtils.setField(empUser, "id", 99L);

        EmployerProfile ep = new EmployerProfile();
        ep.setUser(empUser);
        ep.setFirstName("Azizbek");
        ep.setLastName("Karimov");

        sampleJob = new Job();
        ReflectionTestUtils.setField(sampleJob, "id", 77L);
        sampleJob.setEmployer(ep);
        sampleJob.setProfession(santexnik);
        sampleJob.setRegion(toshkent);
        sampleJob.setDistrict(yunusobod);
        sampleJob.setTitle("Yunusobodda malakali santexnik kerak");
        sampleJob.setDescription("Quvur almashtirish va kran o'rnatish ishlari");
        sampleJob.setPayment(BigDecimal.valueOf(450000));
        sampleJob.setPaymentType(PaymentType.DAILY_RATE);
        sampleJob.setJobType(JobType.DAILY);
        sampleJob.setStatus(JobStatus.ACTIVE);
        sampleJob.setWorkersNeeded(2);
        sampleJob.setCreatedAt(Instant.now());

        when(professionRepository.findByActiveTrueOrderByCategoryAscNameAsc())
                .thenReturn(List.of(santexnik, kunlik));
        when(regionRepository.findAll(any(Sort.class))).thenReturn(List.of(toshkent));
        when(districtRepository.findByRegionIdOrderByNameAsc(14L)).thenReturn(List.of(yunusobod));
        when(jobRepository.countByStatusAndBlockedFalse(JobStatus.ACTIVE)).thenReturn(12L);
        when(workerProfileRepository.count()).thenReturn(60L);
        when(workerProfileRepository.countByAvailableTrue()).thenReturn(20L);
        when(jobRepository.findAll(any(Specification.class), any(Pageable.class)))
                .thenReturn(new PageImpl<>(List.of(sampleJob)));
        when(appSettingsService.get()).thenReturn(new AppSettingsResponse(
                false, true, "Uzbishchi_bot", null, null, null, null,
                false, null, false, null, "LIGHT", "#0284C7", null, null,
                false, null, 0, 0, 0, 0, 0, 0, 0, false
        ));
    }

    @Test
    void slugifyAndAliasesNormalizeUzbekCharsAndCommonMisspellings() {
        assertThat(SeoSlugUtils.slugify("Farg'ona viloyati")).isEqualTo("fargona-viloyati");
        assertThat(SeoSlugUtils.slugify("G‘isht teruvchi")).isEqualTo("gisht-teruvchi");
        assertThat(SeoSlugUtils.findKeywordAlias("hahasharchi"))
                .isPresent()
                .get()
                .extracting(SeoSlugUtils.KeywordAlias::canonicalSlug)
                .isEqualTo("hasharchi");
        assertThat(SeoSlugUtils.findKeywordAlias("hodim"))
                .isPresent()
                .get()
                .extracting(SeoSlugUtils.KeywordAlias::canonicalSlug)
                .isEqualTo("xodim");
    }

    @Test
    void sitemapIncludesHubsAliasesRegionsAndActiveJobs() {
        String xml = seoService.generateSitemapXml();
        assertThat(xml).startsWith("<?xml version=\"1.0\"");
        assertThat(xml).contains("<loc>https://uzbishchi.uz/vakansiyalar</loc>");
        assertThat(xml).contains("<loc>https://uzbishchi.uz/kasb/hasharchi</loc>");
        assertThat(xml).contains("<loc>https://uzbishchi.uz/kasb/mardikor</loc>");
        assertThat(xml).contains("<loc>https://uzbishchi.uz/kasb/santexnik</loc>");
        assertThat(xml).contains("<loc>https://uzbishchi.uz/hudud/toshkent-shahri</loc>");
        assertThat(xml).contains("<loc>https://uzbishchi.uz/hudud/toshkent-shahri/santexnik</loc>");
        assertThat(xml).contains("<loc>https://uzbishchi.uz/ish/77</loc>");
    }

    @Test
    void seoControllerHandlesPagesRedirectsNotFoundAndNeverLeaksPhones() {
        var typoResp = seoController.professionPage("hahasharchi");
        assertThat(typoResp.getStatusCode()).isEqualTo(HttpStatus.MOVED_PERMANENTLY);
        assertThat(typoResp.getHeaders().getFirst("Location")).isEqualTo("/kasb/hasharchi");

        var regionAlias = seoController.regionPage("toshkent");
        assertThat(regionAlias.getStatusCode()).isEqualTo(HttpStatus.MOVED_PERMANENTLY);
        assertThat(regionAlias.getHeaders().getFirst("Location")).isEqualTo("/hudud/toshkent-shahri");

        var unknown = seoController.professionPage("nonexistent-xyz");
        assertThat(unknown.getStatusCode()).isEqualTo(HttpStatus.NOT_FOUND);
        assertThat(unknown.getBody()).contains("noindex");

        var santexnikPage = seoController.professionPage("santexnik");
        assertThat(santexnikPage.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(santexnikPage.getBody()).contains("Yunusobodda malakali santexnik kerak");
        assertThat(santexnikPage.getBody()).contains("application/ld+json");
        assertThat(santexnikPage.getBody()).doesNotContain("901234567");

        var detailResp = seoController.jobDetailPage(77L);
        assertThat(detailResp.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(detailResp.getBody()).contains("\"@type\": \"JobPosting\"");
        assertThat(detailResp.getBody()).contains("\"addressCountry\": \"UZ\"");
        assertThat(detailResp.getBody()).doesNotContain("901234567");
    }

    @Test
    void homeSsrFallbackInjectsSemanticSeoContentIntoEmptyRoot() {
        String rawIndex = "<html><head><title>Ishchi</title></head><body><div id=\"root\"></div></body></html>";
        String enriched = SeoHtmlRenderer.injectHomeSeoFallback(
                rawIndex, seoService.getHomeSnapshot(), "https://uzbishchi.uz");
        assertThat(enriched).contains("<h1>");
        assertThat(enriched).contains("/kasb/hasharchi");
        assertThat(enriched).contains("/kasb/mardikor");
        assertThat(enriched).contains("/kasb/santexnik");
        assertThat(enriched).contains("/hudud/toshkent-shahri");
        assertThat(enriched).contains("/ish/77");
        assertThat(enriched).contains("\"FAQPage\"");
    }
}
