package uz.ishchi.app.profile;

import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;
import uz.ishchi.app.auth.dto.MessageResponse;
import uz.ishchi.app.common.FileStorageService;
import uz.ishchi.app.common.Role;
import uz.ishchi.app.common.exception.ApiException;
import uz.ishchi.app.location.District;
import uz.ishchi.app.location.DistrictRepository;
import uz.ishchi.app.location.Region;
import uz.ishchi.app.location.RegionRepository;
import uz.ishchi.app.profession.Profession;
import uz.ishchi.app.profession.ProfessionRepository;
import uz.ishchi.app.profession.dto.ProfessionResponse;
import uz.ishchi.app.profile.dto.AvatarPresetDto;
import uz.ishchi.app.profile.dto.PrivacySettingsDto;
import uz.ishchi.app.profile.dto.ProfileResponse;
import uz.ishchi.app.profile.dto.ProfileUpdateRequest;
import uz.ishchi.app.profile.dto.UpdatePrivacyRequest;
import uz.ishchi.app.profile.dto.UsernameCheckResponse;
import uz.ishchi.app.profile.dto.WorkExperienceRequest;
import uz.ishchi.app.profile.dto.WorkExperienceResponse;
import uz.ishchi.app.user.RefreshTokenRepository;
import uz.ishchi.app.user.User;
import uz.ishchi.app.user.UserRepository;

import java.util.HashSet;
import java.util.List;
import java.util.Set;

@Service
@RequiredArgsConstructor
public class ProfileService {

    private final WorkerProfileRepository workerProfileRepository;
    private final EmployerProfileRepository employerProfileRepository;
    private final WorkExperienceRepository workExperienceRepository;
    private final RegionRepository regionRepository;
    private final DistrictRepository districtRepository;
    private final ProfessionRepository professionRepository;
    private final FileStorageService fileStorageService;
    private final UserRepository userRepository;
    private final RefreshTokenRepository refreshTokenRepository;

    private static final java.util.regex.Pattern USERNAME_PATTERN =
            java.util.regex.Pattern.compile("^[a-z][a-z0-9_]{3,29}$");
    private static final Set<String> RESERVED_USERNAMES = Set.of(
            "admin", "administrator", "support", "ishchi", "uzbishchi", "system",
            "root", "moderator", "operator", "help", "info", "official"
    );

    @Transactional(readOnly = true)
    public UsernameCheckResponse checkUsernameAvailability(User currentUser, String rawUsername) {
        String normalized = normalizeUsernameInput(rawUsername);
        if (normalized == null) {
            return new UsernameCheckResponse("", false, "Nick kamida 4 ta belgidan iborat bo'lishi kerak");
        }
        String formatError = validateUsernameFormat(normalized);
        if (formatError != null) {
            return new UsernameCheckResponse(normalized, false, formatError);
        }
        if (userRepository.existsByUsernameIgnoreCaseAndIdNot(normalized, currentUser.getId())) {
            return new UsernameCheckResponse(normalized, false, "Bu nick allaqachon band");
        }
        return new UsernameCheckResponse(normalized, true, "@" + normalized + " bo'sh");
    }

    private String normalizeUsernameInput(String raw) {
        if (raw == null) return null;
        String clean = raw.trim();
        while (clean.startsWith("@")) {
            clean = clean.substring(1).trim();
        }
        if (clean.isEmpty()) return null;
        return clean.toLowerCase(java.util.Locale.ROOT);
    }

    private String validateUsernameFormat(String clean) {
        if (!USERNAME_PATTERN.matcher(clean).matches()) {
            return "Nick harf bilan boshlanib, faqat a-z, 0-9 va _ dan (4-30 belgi) iborat bo'lishi kerak";
        }
        if (clean.contains("__")) {
            return "Ketma-ket ikkita '_' ishlatib bo'lmaydi";
        }
        if (RESERVED_USERNAMES.contains(clean)) {
            return "Bu nick tizim uchun ajratilgan";
        }
        return null;
    }

    private void applyUsernameUpdate(User user, ProfileUpdateRequest request) {
        if (Boolean.TRUE.equals(request.clearUsername())) {
            user.setUsername(null);
            userRepository.save(user);
            return;
        }
        if (request.username() == null) {
            return;
        }
        String normalized = normalizeUsernameInput(request.username());
        if (normalized == null) {
            user.setUsername(null);
            userRepository.save(user);
            return;
        }
        String formatError = validateUsernameFormat(normalized);
        if (formatError != null) {
            throw ApiException.badRequest(formatError);
        }
        if (userRepository.existsByUsernameIgnoreCaseAndIdNot(normalized, user.getId())) {
            throw ApiException.conflict("Bu nick allaqachon band");
        }
        user.setUsername(normalized);
        userRepository.save(user);
    }

    @Transactional(readOnly = true)
    public ProfileResponse getProfile(User user) {
        if (user.getRole() == Role.WORKER) {
            WorkerProfile p = workerProfileRepository.findByUserId(user.getId())
                    .orElseThrow(() -> ApiException.notFound("Profil topilmadi"));
            return toResponse(user, p);
        } else if (user.getRole() == Role.EMPLOYER) {
            EmployerProfile p = employerProfileRepository.findByUserId(user.getId())
                    .orElseThrow(() -> ApiException.notFound("Profil topilmadi"));
            return toResponse(user, p);
        }
        throw ApiException.badRequest("Administrator uchun profil mavjud emas");
    }

    @Transactional
    public ProfileResponse updateProfile(User user, ProfileUpdateRequest request) {
        User managedUser = userRepository.findById(user.getId())
                .orElseThrow(() -> ApiException.notFound("Foydalanuvchi topilmadi"));
        applyUsernameUpdate(managedUser, request);

        Region region = null;
        District district = null;
        if (request.regionId() != null) {
            region = regionRepository.findById(request.regionId())
                    .orElseThrow(() -> ApiException.badRequest("Viloyat topilmadi"));
        }
        if (request.districtId() != null) {
            district = districtRepository.findById(request.districtId())
                    .orElseThrow(() -> ApiException.badRequest("Tuman/shahar topilmadi"));
        }

        if (user.getRole() == Role.WORKER) {
            WorkerProfile p = workerProfileRepository.findByUserId(user.getId())
                    .orElseThrow(() -> ApiException.notFound("Profil topilmadi"));

            Region targetRegion = region != null ? region : p.getRegion();
            District targetDistrict = district != null ? district : p.getDistrict();
            if (!targetDistrict.getRegion().getId().equals(targetRegion.getId())) {
                throw ApiException.badRequest("Tanlangan tuman ushbu viloyatga tegishli emas");
            }

            if (request.firstName() != null) p.setFirstName(request.firstName());
            if (request.lastName() != null) p.setLastName(request.lastName());
            if (region != null) p.setRegion(region);
            if (district != null) p.setDistrict(district);
            if (request.about() != null) p.setAbout(request.about());
            if (request.experienceYears() != null) p.setExperienceYears(request.experienceYears());
            if (request.available() != null) p.setAvailable(request.available());
            if (request.professionIds() != null) {
                p.setProfessions(new HashSet<>(resolveProfessions(request.professionIds())));
            }
            if (request.latitude() != null) p.setLatitude(request.latitude());
            if (request.longitude() != null) p.setLongitude(request.longitude());
            if (Boolean.TRUE.equals(request.clearLocation())) {
                p.setLatitude(null);
                p.setLongitude(null);
            }
            if (request.workPreference() != null) p.setWorkPreference(request.workPreference());
            if (request.hasDriverLicense() != null) p.setHasDriverLicense(request.hasDriverLicense());
            if (request.driverLicenseCategories() != null) p.setDriverLicenseCategories(request.driverLicenseCategories());
            if (request.availableToday() != null) {
                p.setAvailableUntil(request.availableToday() ? endOfTodayInTashkent() : null);
            }
            syncSharedToEmployer(managedUser.getId(), p);
            return toResponse(managedUser, p);
        } else if (user.getRole() == Role.EMPLOYER) {
            EmployerProfile p = employerProfileRepository.findByUserId(user.getId())
                    .orElseThrow(() -> ApiException.notFound("Profil topilmadi"));

            Region targetRegion = region != null ? region : p.getRegion();
            District targetDistrict = district != null ? district : p.getDistrict();
            if (!targetDistrict.getRegion().getId().equals(targetRegion.getId())) {
                throw ApiException.badRequest("Tanlangan tuman ushbu viloyatga tegishli emas");
            }

            if (request.firstName() != null) p.setFirstName(request.firstName());
            if (request.lastName() != null) p.setLastName(request.lastName());
            if (region != null) p.setRegion(region);
            if (district != null) p.setDistrict(district);
            if (request.about() != null) p.setAbout(request.about());
            if (request.latitude() != null) p.setLatitude(request.latitude());
            if (request.longitude() != null) p.setLongitude(request.longitude());
            if (Boolean.TRUE.equals(request.clearLocation())) {
                p.setLatitude(null);
                p.setLongitude(null);
            }
            syncSharedToWorker(managedUser.getId(), p);
            return toResponse(managedUser, p);
        }
        throw ApiException.badRequest("Administrator uchun profil mavjud emas");
    }

    private static final List<AvatarPresetDto> PRESET_AVATARS = List.of(
            new AvatarPresetDto("worker_1", "Quruvchi / Usta", "/assets/avatars/avatar_worker_1.png"),
            new AvatarPresetDto("worker_2", "Usta / Duradgor", "/assets/avatars/avatar_worker_2.png"),
            new AvatarPresetDto("electrician", "Elektrik / Montajchi", "/assets/avatars/avatar_electrician.png"),
            new AvatarPresetDto("painter", "Pardozchi / Bo'yoqchi", "/assets/avatars/avatar_painter.png"),
            new AvatarPresetDto("mechanic", "Avtochilanar / Texnik", "/assets/avatars/avatar_mechanic.png"),
            new AvatarPresetDto("driver", "Haydovchi", "/assets/avatars/avatar_driver.png"),
            new AvatarPresetDto("chef", "Oshpaz / Pazanda", "/assets/avatars/avatar_chef.png"),
            new AvatarPresetDto("tailor", "Tikuvchi / Dizayner", "/assets/avatars/avatar_tailor.png"),
            new AvatarPresetDto("businessman", "Ish beruvchi (Erkak)", "/assets/avatars/avatar_businessman.png"),
            new AvatarPresetDto("businesswoman", "Ish beruvchi (Ayol)", "/assets/avatars/avatar_businesswoman.png"),
            new AvatarPresetDto("young_man", "Yordamchi ishchi", "/assets/avatars/avatar_young_man.png"),
            new AvatarPresetDto("neutral", "Neytral profil", "/assets/avatars/avatar_neutral.png")
    );

    public List<AvatarPresetDto> getAvatarPresets() {
        return PRESET_AVATARS;
    }

    @Transactional
    public ProfileResponse setPresetAvatar(User user, String avatarUrl) {
        if (avatarUrl == null || avatarUrl.isBlank()) {
            throw ApiException.badRequest("Avatar tanlanmadi");
        }
        if (!avatarUrl.startsWith("/assets/avatars/") && !avatarUrl.startsWith("/avatars/")) {
            throw ApiException.badRequest("Noto'g'ri avatar manzili");
        }
        if (user.getRole() == Role.WORKER) {
            WorkerProfile p = workerProfileRepository.findByUserId(user.getId())
                    .orElseThrow(() -> ApiException.notFound("Profil topilmadi"));
            fileStorageService.deleteAfterCommit(p.getAvatarUrl());
            p.setAvatarUrl(avatarUrl);
            syncAvatarToEmployer(user.getId(), avatarUrl);
            return toResponse(user, p);
        } else if (user.getRole() == Role.EMPLOYER) {
            EmployerProfile p = employerProfileRepository.findByUserId(user.getId())
                    .orElseThrow(() -> ApiException.notFound("Profil topilmadi"));
            fileStorageService.deleteAfterCommit(p.getAvatarUrl());
            p.setAvatarUrl(avatarUrl);
            syncAvatarToWorker(user.getId(), avatarUrl);
            return toResponse(user, p);
        }
        throw ApiException.badRequest("Administrator uchun profil mavjud emas");
    }

    @Transactional
    public ProfileResponse deleteAvatar(User user) {
        if (user.getRole() == Role.WORKER) {
            WorkerProfile p = workerProfileRepository.findByUserId(user.getId())
                    .orElseThrow(() -> ApiException.notFound("Profil topilmadi"));
            fileStorageService.deleteAfterCommit(p.getAvatarUrl());
            p.setAvatarUrl(null);
            syncAvatarToEmployer(user.getId(), null);
            return toResponse(user, p);
        } else if (user.getRole() == Role.EMPLOYER) {
            EmployerProfile p = employerProfileRepository.findByUserId(user.getId())
                    .orElseThrow(() -> ApiException.notFound("Profil topilmadi"));
            fileStorageService.deleteAfterCommit(p.getAvatarUrl());
            p.setAvatarUrl(null);
            syncAvatarToWorker(user.getId(), null);
            return toResponse(user, p);
        }
        throw ApiException.badRequest("Administrator uchun profil mavjud emas");
    }

    @Transactional
    public ProfileResponse uploadAvatar(User user, MultipartFile file) {
        String url = fileStorageService.storeAvatar(file);
        if (user.getRole() == Role.WORKER) {
            WorkerProfile p = workerProfileRepository.findByUserId(user.getId())
                    .orElseThrow(() -> ApiException.notFound("Profil topilmadi"));
            fileStorageService.deleteAfterCommit(p.getAvatarUrl());
            p.setAvatarUrl(url);
            syncAvatarToEmployer(user.getId(), url);
            return toResponse(user, p);
        } else if (user.getRole() == Role.EMPLOYER) {
            EmployerProfile p = employerProfileRepository.findByUserId(user.getId())
                    .orElseThrow(() -> ApiException.notFound("Profil topilmadi"));
            fileStorageService.deleteAfterCommit(p.getAvatarUrl());
            p.setAvatarUrl(url);
            syncAvatarToWorker(user.getId(), url);
            return toResponse(user, p);
        }
        throw ApiException.badRequest("Administrator uchun profil mavjud emas");
    }

    @Transactional
    public ProfileResponse addExperience(User user, WorkExperienceRequest request) {
        WorkerProfile p = requireOwnWorkerProfile(user);
        validateExperienceDates(request.startDate(), request.endDate());

        WorkExperience e = new WorkExperience();
        e.setWorker(p);
        e.setCompanyName(request.companyName());
        e.setPositionTitle(request.positionTitle());
        e.setDescription(request.description());
        e.setStartDate(request.startDate());
        e.setEndDate(request.endDate());
        workExperienceRepository.save(e);
        return toResponse(user, p);
    }

    @Transactional
    public ProfileResponse updateExperience(User user, Long experienceId, WorkExperienceRequest request) {
        WorkerProfile p = requireOwnWorkerProfile(user);
        validateExperienceDates(request.startDate(), request.endDate());

        WorkExperience e = workExperienceRepository.findByIdAndWorkerId(experienceId, p.getId())
                .orElseThrow(() -> ApiException.notFound("Ish tajribasi topilmadi"));
        e.setCompanyName(request.companyName());
        e.setPositionTitle(request.positionTitle());
        e.setDescription(request.description());
        e.setStartDate(request.startDate());
        e.setEndDate(request.endDate());
        return toResponse(user, p);
    }

    @Transactional
    public ProfileResponse deleteExperience(User user, Long experienceId) {
        WorkerProfile p = requireOwnWorkerProfile(user);
        WorkExperience e = workExperienceRepository.findByIdAndWorkerId(experienceId, p.getId())
                .orElseThrow(() -> ApiException.notFound("Ish tajribasi topilmadi"));
        workExperienceRepository.delete(e);
        return toResponse(user, p);
    }

    /**
     * Expiry for "I can work today" — midnight in Tashkent, since that is the day the worker means,
     * not 24 hours from whenever they happened to tap it.
     */
    private static java.time.Instant endOfTodayInTashkent() {
        java.time.ZoneId zone = java.time.ZoneId.of("Asia/Tashkent");
        return java.time.LocalDate.now(zone).plusDays(1).atStartOfDay(zone).toInstant();
    }

    /**
     * findAllById() drops ids that do not exist without a word, so a typo used to be saved as
     * "no professions" instead of being rejected the way every other unknown id is.
     */
    private List<Profession> resolveProfessions(List<Long> professionIds) {
        List<Profession> professions = professionRepository.findAllById(professionIds);
        if (professions.size() != new HashSet<>(professionIds).size()) {
            throw ApiException.badRequest("Tanlangan kasblardan biri topilmadi");
        }
        return professions;
    }

    private void validateExperienceDates(java.time.LocalDate start, java.time.LocalDate end) {
        if (end != null && end.isBefore(start)) {
            throw ApiException.badRequest("Tugash sanasi boshlanish sanasidan oldin bo'lishi mumkin emas");
        }
    }

    private WorkerProfile requireOwnWorkerProfile(User user) {
        if (user.getRole() != Role.WORKER) {
            throw ApiException.badRequest("Faqat ishchilar ish tajribasi qo'sha oladi");
        }
        return workerProfileRepository.findByUserId(user.getId())
                .orElseThrow(() -> ApiException.notFound("Profil topilmadi"));
    }

    private void syncSharedToEmployer(Long userId, WorkerProfile source) {
        employerProfileRepository.findByUserId(userId).ifPresent(target -> {
            target.setFirstName(source.getFirstName());
            target.setLastName(source.getLastName());
            target.setAvatarUrl(source.getAvatarUrl());
            target.setRegion(source.getRegion());
            target.setDistrict(source.getDistrict());
            target.setLatitude(source.getLatitude());
            target.setLongitude(source.getLongitude());
            if ((target.getAbout() == null || target.getAbout().isBlank())
                    && source.getAbout() != null && !source.getAbout().isBlank()) {
                target.setAbout(source.getAbout());
            }
        });
    }

    private void syncSharedToWorker(Long userId, EmployerProfile source) {
        workerProfileRepository.findByUserId(userId).ifPresent(target -> {
            target.setFirstName(source.getFirstName());
            target.setLastName(source.getLastName());
            target.setAvatarUrl(source.getAvatarUrl());
            target.setRegion(source.getRegion());
            target.setDistrict(source.getDistrict());
            target.setLatitude(source.getLatitude());
            target.setLongitude(source.getLongitude());
            if ((target.getAbout() == null || target.getAbout().isBlank())
                    && source.getAbout() != null && !source.getAbout().isBlank()) {
                target.setAbout(source.getAbout());
            }
        });
    }

    private void syncAvatarToEmployer(Long userId, String avatarUrl) {
        employerProfileRepository.findByUserId(userId).ifPresent(target -> target.setAvatarUrl(avatarUrl));
    }

    private void syncAvatarToWorker(Long userId, String avatarUrl) {
        workerProfileRepository.findByUserId(userId).ifPresent(target -> target.setAvatarUrl(avatarUrl));
    }

    private ProfileResponse toResponse(User user, WorkerProfile p) {
        Set<Profession> professions = p.getProfessions();
        List<ProfessionResponse> professionResponses = professions.stream().map(ProfessionResponse::from).toList();
        List<WorkExperienceResponse> experiences = workExperienceRepository
                .findByWorkerIdOrderByStartDateDesc(p.getId())
                .stream().map(WorkExperienceResponse::from).toList();
        return new ProfileResponse(
                user.getId(), user.getPhone(), user.getUsername(), user.getRole(),
                p.getFirstName(), p.getLastName(), p.getAvatarUrl(),
                p.getRegion().getId(), p.getRegion().getName(),
                p.getDistrict().getId(), p.getDistrict().getName(),
                p.getAbout(), p.getExperienceYears(), p.isAvailable(),
                professionResponses,
                p.getLatitude(), p.getLongitude(), p.getWorkPreference(),
                p.isHasDriverLicense(), p.getDriverLicenseCategories(), experiences,
                p.getAvailableUntil(), p.getRatingAverage(), p.getRatingCount(), p.isVerified(),
                true, professionResponses
        );
    }

    private ProfileResponse toResponse(User user, EmployerProfile p) {
        WorkerProfile worker = workerProfileRepository.findByUserId(user.getId()).orElse(null);
        boolean hasWorkerProfile = worker != null;
        List<ProfessionResponse> workerProfessions = worker != null
                ? worker.getProfessions().stream().map(ProfessionResponse::from).toList()
                : List.of();
        return new ProfileResponse(
                user.getId(), user.getPhone(), user.getUsername(), user.getRole(),
                p.getFirstName(), p.getLastName(), p.getAvatarUrl(),
                p.getRegion().getId(), p.getRegion().getName(),
                p.getDistrict().getId(), p.getDistrict().getName(),
                p.getAbout(), null, null, null,
                p.getLatitude(), p.getLongitude(), null,
                null, null, null,
                null, p.getRatingAverage(), p.getRatingCount(), p.isVerified(),
                hasWorkerProfile, workerProfessions
        );
    }

    @Transactional(readOnly = true)
    public PrivacySettingsDto getPrivacySettings(User user) {
        User stored = userRepository.findById(user.getId())
                .orElseThrow(() -> ApiException.notFound("Foydalanuvchi topilmadi"));
        return new PrivacySettingsDto(stored.isShowOnlineStatus(), stored.isHidePhoneInSearch());
    }

    @Transactional
    public PrivacySettingsDto updatePrivacySettings(User user, UpdatePrivacyRequest request) {
        User stored = userRepository.findById(user.getId())
                .orElseThrow(() -> ApiException.notFound("Foydalanuvchi topilmadi"));
        if (request != null) {
            if (request.showOnlineStatus() != null) {
                stored.setShowOnlineStatus(request.showOnlineStatus());
            }
            if (request.hidePhoneInSearch() != null) {
                stored.setHidePhoneInSearch(request.hidePhoneInSearch());
            }
            userRepository.save(stored);
        }
        return new PrivacySettingsDto(stored.isShowOnlineStatus(), stored.isHidePhoneInSearch());
    }

    @Transactional
    public MessageResponse deleteAccount(User user) {
        user.setActive(false);
        userRepository.save(user);
        refreshTokenRepository.revokeAllForUser(user.getId());
        return new MessageResponse("Hisob muvaffaqiyatli o'chirildi");
    }
}
