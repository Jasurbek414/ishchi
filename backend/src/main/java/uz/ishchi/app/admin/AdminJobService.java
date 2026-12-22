package uz.ishchi.app.admin;

import lombok.RequiredArgsConstructor;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import uz.ishchi.app.admin.dto.AdminJobCreateRequest;
import uz.ishchi.app.admin.dto.AdminJobResponse;
import uz.ishchi.app.admin.dto.AdminJobUpdateRequest;
import uz.ishchi.app.common.JobStatus;
import uz.ishchi.app.common.Role;
import uz.ishchi.app.common.exception.ApiException;
import uz.ishchi.app.job.Job;
import uz.ishchi.app.job.JobApplicationRepository;
import uz.ishchi.app.job.JobRepository;
import uz.ishchi.app.location.District;
import uz.ishchi.app.location.DistrictRepository;
import uz.ishchi.app.location.Region;
import uz.ishchi.app.location.RegionRepository;
import uz.ishchi.app.profession.Profession;
import uz.ishchi.app.profession.ProfessionRepository;
import uz.ishchi.app.profile.EmployerProfile;
import uz.ishchi.app.profile.EmployerProfileRepository;
import uz.ishchi.app.user.User;
import uz.ishchi.app.user.UserRepository;

import java.util.UUID;

/** Handles admin creation and editing of job listings without bloating {@link AdminService}. */
@Service
@RequiredArgsConstructor
public class AdminJobService {

    private static final String PLATFORM_EMPLOYER_PHONE = "+998000000000";

    private final UserRepository userRepository;
    private final EmployerProfileRepository employerProfileRepository;
    private final JobRepository jobRepository;
    private final JobApplicationRepository jobApplicationRepository;
    private final ProfessionRepository professionRepository;
    private final RegionRepository regionRepository;
    private final DistrictRepository districtRepository;
    private final PasswordEncoder passwordEncoder;

    @Transactional
    public AdminJobResponse createJob(AdminJobCreateRequest request) {
        Region region = regionRepository.findById(request.regionId())
                .orElseThrow(() -> ApiException.badRequest("Viloyat topilmadi"));
        District district = districtRepository.findById(request.districtId())
                .orElseThrow(() -> ApiException.badRequest("Tuman/shahar topilmadi"));
        if (!district.getRegion().getId().equals(region.getId())) {
            throw ApiException.badRequest("Tanlangan tuman ushbu viloyatga tegishli emas");
        }
        Profession profession = professionRepository.findById(request.professionId())
                .orElseThrow(() -> ApiException.badRequest("Kasb topilmadi"));

        EmployerProfile employer = resolveEmployer(request.employerPhone(), region, district);

        Job job = new Job();
        job.setEmployer(employer);
        job.setTitle(request.title().trim());
        job.setDescription(request.description().trim());
        job.setProfession(profession);
        job.setRegion(region);
        job.setDistrict(district);
        job.setPayment(request.payment());
        job.setPaymentType(request.paymentType());
        job.setJobType(request.jobType());
        job.setWorkersNeeded(request.workersNeeded() != null ? request.workersNeeded() : 1);
        job.setUrgent(Boolean.TRUE.equals(request.urgent()));
        job.setStatus(JobStatus.ACTIVE);
        return AdminJobResponse.from(jobRepository.save(job), 0L);
    }

    @Transactional
    public AdminJobResponse updateJob(Long jobId, AdminJobUpdateRequest request) {
        Job job = jobRepository.findById(jobId)
                .orElseThrow(() -> ApiException.notFound("Buyurtma topilmadi"));
        if (request.title() != null && !request.title().isBlank()) {
            job.setTitle(request.title().trim());
        }
        if (request.description() != null && !request.description().isBlank()) {
            job.setDescription(request.description().trim());
        }
        if (request.professionId() != null) {
            job.setProfession(professionRepository.findById(request.professionId())
                    .orElseThrow(() -> ApiException.badRequest("Kasb topilmadi")));
        }
        Region nextRegion = request.regionId() != null
                ? regionRepository.findById(request.regionId())
                        .orElseThrow(() -> ApiException.badRequest("Viloyat topilmadi"))
                : job.getRegion();
        District nextDistrict = request.districtId() != null
                ? districtRepository.findById(request.districtId())
                        .orElseThrow(() -> ApiException.badRequest("Tuman/shahar topilmadi"))
                : job.getDistrict();
        if (!nextDistrict.getRegion().getId().equals(nextRegion.getId())) {
            throw ApiException.badRequest("Tanlangan tuman ushbu viloyatga tegishli emas");
        }
        job.setRegion(nextRegion);
        job.setDistrict(nextDistrict);

        if (request.payment() != null) job.setPayment(request.payment());
        if (request.paymentType() != null) job.setPaymentType(request.paymentType());
        if (request.jobType() != null) job.setJobType(request.jobType());
        if (request.workersNeeded() != null) job.setWorkersNeeded(request.workersNeeded());
        if (request.urgent() != null) job.setUrgent(request.urgent());

        return AdminJobResponse.from(jobRepository.save(job), jobApplicationRepository.countByJobId(jobId));
    }

    private EmployerProfile resolveEmployer(String employerPhone, Region region, District district) {
        String cleanPhone = employerPhone != null ? employerPhone.trim() : "";
        if (!cleanPhone.isEmpty()) {
            User user = userRepository.findByPhone(cleanPhone)
                    .orElseThrow(() -> ApiException.badRequest("Bu telefon raqamli foydalanuvchi topilmadi"));
            return employerProfileRepository.findByUserId(user.getId())
                    .orElseThrow(() -> ApiException.badRequest("Ushbu foydalanuvchida ish beruvchi profili yo'q"));
        }
        User platformUser = userRepository.findByPhone(PLATFORM_EMPLOYER_PHONE)
                .orElseGet(() -> {
                    User u = new User(PLATFORM_EMPLOYER_PHONE, passwordEncoder.encode(UUID.randomUUID().toString()), Role.EMPLOYER);
                    u.setVerified(true);
                    u.setRegistered(true);
                    u.setActive(true);
                    return userRepository.save(u);
                });
        return employerProfileRepository.findByUserId(platformUser.getId())
                .orElseGet(() -> {
                    EmployerProfile ep = new EmployerProfile();
                    ep.setUser(platformUser);
                    ep.setFirstName("Ishchi");
                    ep.setLastName("Platformasi");
                    ep.setRegion(region);
                    ep.setDistrict(district);
                    ep.setVerified(true);
                    return employerProfileRepository.save(ep);
                });
    }
}
