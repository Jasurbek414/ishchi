import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../core/api_exception.dart';
import '../../l10n/l10n_x.dart';
import '../../models/enums.dart';
import '../../models/job.dart';
import '../../state/app_settings_provider.dart';
import '../../state/core_providers.dart';
import '../../state/job_providers.dart';
import '../../state/profile_provider.dart';
import '../../state/wallet_provider.dart';
import '../../widgets/job_form/job_form_common.dart';
import '../../widgets/job_form/job_step_details.dart';
import '../../widgets/job_form/job_step_review.dart';
import '../../widgets/job_form/job_step_terms.dart';

class JobFormScreen extends ConsumerStatefulWidget {
  const JobFormScreen({super.key, this.jobId});

  final int? jobId;

  @override
  ConsumerState<JobFormScreen> createState() => _JobFormScreenState();
}

class _JobFormScreenState extends ConsumerState<JobFormScreen> {
  static const _extraMarker = "\n\nQo'shimcha shartlar:\n";

  final _scrollController = ScrollController();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _paymentController = TextEditingController();
  final _durationValueController = TextEditingController(text: '1');
  final _extraConditionsController = TextEditingController();

  int _currentStep = 0; // 0=Ma'lumotlar, 1=Shartlar, 2=Ko'rib chiqish
  int? _professionId;
  int? _regionId;
  int? _districtId;
  PaymentType _paymentType = PaymentType.fixed;
  JobType _jobType = JobType.daily;
  DurationUnit _durationUnit = DurationUnit.day;
  DateTime? _startDate;
  LatLng? _location;
  int _workersNeeded = 1;
  bool _urgent = false;
  bool _autoFilledDurationFromDaily = true;

  bool _loaded = false;
  bool _saving = false;
  bool _uploadingImages = false;
  String? _error;
  int? _createdJobId; // prevents duplicate creation/charge if image upload fails and user retries

  final List<JobImage> _existingImages = [];
  final List<XFile> _pendingImages = [];
  final Set<int> _removingImageIds = {};
  String _paymentMethod = 'STARS';

  bool get _isEdit => widget.jobId != null;

  @override
  void initState() {
    super.initState();
    if (_isEdit) {
      _loadExisting();
    } else {
      final profile = ref.read(profileProvider).valueOrNull;
      if (profile != null) {
        _regionId = profile.regionId;
        _districtId = profile.districtId;
      }
      _loaded = true;
    }
  }

  Future<void> _loadExisting() async {
    try {
      final job = await ref.read(jobRepositoryProvider).getById(widget.jobId!);
      _titleController.text = job.title;
      final splitIdx = job.description.indexOf(_extraMarker);
      if (splitIdx >= 0) {
        _descriptionController.text = job.description.substring(0, splitIdx);
        _extraConditionsController.text = job.description.substring(splitIdx + _extraMarker.length);
      } else {
        _descriptionController.text = job.description;
      }

      if (job.payment % 1 == 0) {
        _paymentController.text = formatDigitsWithSpaces('${job.payment.round()}');
      } else {
        _paymentController.text = job.payment.toString();
      }
      _workersNeeded = job.workersNeeded.clamp(1, 50);
      _professionId = job.professionId;
      _regionId = job.regionId;
      _districtId = job.districtId;
      _paymentType = job.paymentType;
      _urgent = job.urgent;
      _jobType = job.jobType;
      _startDate = job.startDate;
      _durationValueController.text = job.durationValue?.toString() ?? '';
      _autoFilledDurationFromDaily = false;
      _durationUnit = job.durationUnit ?? DurationUnit.day;
      if (job.latitude != null && job.longitude != null) {
        _location = LatLng(job.latitude!, job.longitude!);
      }
      _existingImages
        ..clear()
        ..addAll(job.images);
    } on ApiException catch (e) {
      _error = e.message;
    } finally {
      if (mounted) setState(() => _loaded = true);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _titleController.dispose();
    _descriptionController.dispose();
    _paymentController.dispose();
    _durationValueController.dispose();
    _extraConditionsController.dispose();
    super.dispose();
  }

  void _scrollToTop() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  void _goToStep(int step) {
    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      _currentStep = step;
    });
    _scrollToTop();
  }

  bool _validateStep1() {
    final title = _titleController.text.trim();
    final desc = _descriptionController.text.trim();
    if (title.length < 3) {
      setState(() => _error = "Ish nomini kamida 3 ta harf bilan kiriting");
      _scrollToTop();
      return false;
    }
    if (desc.length < 10) {
      setState(() => _error = "Ish tavsifini kamida 10 ta belgi bilan batafsil yozing");
      _scrollToTop();
      return false;
    }
    if (_professionId == null) {
      setState(() => _error = "Kasb (toifa) ni tanlang");
      _scrollToTop();
      return false;
    }
    if (_regionId == null || _districtId == null) {
      setState(() => _error = "Viloyat va tuman/shaharni tanlang");
      _scrollToTop();
      return false;
    }
    return true;
  }

  bool _validateStep2() {
    final payment = parseFormattedAmount(_paymentController.text);
    if (payment == null || payment <= 0) {
      setState(() => _error = "To'lov miqdorini 0 dan katta kiriting");
      _scrollToTop();
      return false;
    }
    final durText = _durationValueController.text.trim();
    if (durText.isNotEmpty) {
      final durVal = int.tryParse(durText);
      if (durVal == null || durVal < 1) {
        setState(() => _error = "Davomiylik kamida 1 bo'lishi kerak");
        _scrollToTop();
        return false;
      }
    }
    if (_workersNeeded < 1) {
      setState(() => _error = "Kerakli ishchilar soni kamida 1 bo'lishi kerak");
      _scrollToTop();
      return false;
    }
    return true;
  }

  void _handleNext() {
    FocusScope.of(context).unfocus();
    if (_currentStep == 0) {
      if (_validateStep1()) _goToStep(1);
    } else if (_currentStep == 1) {
      if (_validateStep2()) _goToStep(2);
    } else {
      _submit();
    }
  }

  void _handleBack() {
    FocusScope.of(context).unfocus();
    if (_currentStep > 0) {
      _goToStep(_currentStep - 1);
    } else {
      context.pop();
    }
  }

  void _handleJobTypeChanged(JobType type) {
    setState(() {
      _jobType = type;
      if (type == JobType.daily) {
        _durationUnit = DurationUnit.day;
        if (_durationValueController.text.trim().isEmpty) {
          _durationValueController.text = '1';
          _autoFilledDurationFromDaily = true;
        }
      } else if (type == JobType.temporary) {
        if (_autoFilledDurationFromDaily && _durationValueController.text.trim() == '1') {
          _durationValueController.clear();
          _autoFilledDurationFromDaily = false;
        }
        _durationUnit = DurationUnit.day;
      } else {
        if (_autoFilledDurationFromDaily && _durationValueController.text.trim() == '1') {
          _durationValueController.clear();
          _autoFilledDurationFromDaily = false;
        }
        _durationUnit = DurationUnit.month;
      }
    });
  }

  Future<void> _pickImages() async {
    final remaining = JobStepDetails.maxPhotos - (_existingImages.length + _pendingImages.length);
    if (remaining <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Maksimum ${JobStepDetails.maxPhotos} ta rasm yuklash mumkin")),
      );
      return;
    }
    try {
      final picked = await ImagePicker().pickMultiImage(imageQuality: 85);
      if (!mounted || picked.isEmpty) return;
      setState(() {
        _pendingImages.addAll(picked.take(remaining));
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Galereyaga ruxsat berilmadi')),
        );
      }
    }
  }

  Future<void> _removeExistingImage(JobImage image) async {
    setState(() => _removingImageIds.add(image.id));
    try {
      await ref.read(jobRepositoryProvider).deleteImage(widget.jobId!, image.id);
      if (mounted) setState(() => _existingImages.removeWhere((i) => i.id == image.id));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _removingImageIds.remove(image.id));
    }
  }

  Future<void> _pickStartDate() async {
    final now = DateTime.now();
    final minAllowed = now.subtract(const Duration(days: 1));
    final maxAllowed = now.add(const Duration(days: 365));
    final initial = _startDate ?? now;
    final firstDate = initial.isBefore(minAllowed) ? initial : minAllowed;
    final lastDate = initial.isAfter(maxAllowed) ? initial : maxAllowed;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (picked != null && mounted) setState(() => _startDate = picked);
  }

  String _combinedDescription() {
    final base = _descriptionController.text.trim();
    final extra = _extraConditionsController.text.trim();
    if (extra.isEmpty) return base;
    final full = '$base$_extraMarker$extra';
    return full.length <= 4000 ? full : full.substring(0, 4000);
  }

  Future<void> _submit() async {
    if (!_validateStep1()) {
      _goToStep(0);
      return;
    }
    if (!_validateStep2()) {
      _goToStep(1);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final payment = parseFormattedAmount(_paymentController.text)!;
    final durVal = int.tryParse(_durationValueController.text.trim());
    final description = _combinedDescription();

    try {
      final repo = ref.read(jobRepositoryProvider);
      int jobId;
      if (_isEdit) {
        jobId = widget.jobId!;
        await repo.update(
          jobId,
          title: _titleController.text.trim(),
          description: description,
          professionId: _professionId,
          regionId: _regionId,
          districtId: _districtId,
          payment: payment,
          paymentType: _paymentType,
          urgent: _urgent,
          jobType: _jobType,
          workersNeeded: _workersNeeded,
          startDate: _startDate,
          clearStartDate: _startDate == null,
          durationValue: durVal,
          durationUnit: durVal != null ? _durationUnit : null,
          clearDuration: durVal == null,
          latitude: _location?.latitude,
          longitude: _location?.longitude,
          clearLocation: _location == null,
        );
      } else if (_createdJobId != null) {
        // Idempotent retry if only image upload failed previously
        jobId = _createdJobId!;
      } else {
        final settings = ref.read(appSettingsProvider).valueOrNull;
        final hasMoney = (settings?.jobPostingFee ?? 0) > 0;
        final hasStars = (settings?.starsEnabled ?? false) &&
            (settings?.allowStarPayment ?? true) &&
            (settings?.jobPostingFeeStars ?? 0) > 0;
        final String? effectivePaymentMethod;
        if (!hasStars && !hasMoney) {
          effectivePaymentMethod = null;
        } else if (hasStars && (_paymentMethod == 'STARS' || !hasMoney)) {
          effectivePaymentMethod = 'STARS';
        } else {
          effectivePaymentMethod = 'MONEY';
        }
        final created = await repo.create(
          title: _titleController.text.trim(),
          description: description,
          professionId: _professionId!,
          regionId: _regionId!,
          districtId: _districtId!,
          payment: payment,
          paymentType: _paymentType,
          urgent: _urgent,
          jobType: _jobType,
          workersNeeded: _workersNeeded,
          startDate: _startDate,
          durationValue: durVal,
          durationUnit: durVal != null ? _durationUnit : null,
          latitude: _location?.latitude,
          longitude: _location?.longitude,
          paymentMethod: effectivePaymentMethod,
        );
        jobId = created.id;
        _createdJobId = jobId;
        ref.invalidate(walletProvider);
        ref.invalidate(walletTransactionsProvider);
        ref.invalidate(starTransactionsProvider);
      }

      if (_pendingImages.isNotEmpty) {
        setState(() => _uploadingImages = true);
        await repo.uploadImages(jobId, _pendingImages.map((f) => f.path).toList());
        _pendingImages.clear();
      }

      for (final s in [null, ...JobStatus.values]) {
        ref.invalidate(myJobsProvider(s));
      }
      ref.invalidate(jobDetailProvider(jobId));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_isEdit ? "Buyurtma yangilandi" : "Buyurtma muvaffaqiyatli joylandi!"),
          ),
        );
        context.pop();
      }
    } on ApiException catch (e) {
      if (e.errorCode == 'INSUFFICIENT_BALANCE' && mounted) {
        showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(context.l10n.insufficientBalanceTitle),
            content: Text(e.message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(context.l10n.commonClose),
              ),
              FilledButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                  context.push('/profile/wallet');
                },
                child: Text(context.l10n.topUpWalletAction),
              ),
            ],
          ),
        );
      } else {
        setState(() {
          _error = _createdJobId != null
              ? "Buyurtma joylandi, lekin rasmlarni yuklashda xatolik: ${e.message}. Qayta urinib ko'ring."
              : e.message;
        });
      }
    } catch (e) {
      setState(() => _error = '$e');
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
          _uploadingImages = false;
        });
      }
    }
  }

  void _showHelpDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Buyurtma berish yo'riqnomasi"),
        content: const Text(
          "1-bosqich: Ish nomi, batafsil tavsif, kasb, hudud va xohlasangiz xarita hamda rasmlarni kiriting.\n\n"
          "2-bosqich: Ish turi (bir kunlik, bir necha kunlik yoki doimiy), to'lov turi, narx va ishchilar sonini belgilang.\n\n"
          "3-bosqich: Barcha ma'lumotlarni tekshirib, e'lonni joylang.",
        ),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kJobFormBlue),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tushunarli'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (!_loaded) {
      return Scaffold(
        backgroundColor: isDark ? const Color(0xFF0F131A) : kJobFormBgLight,
        body: const Center(child: CircularProgressIndicator(color: kJobFormBlue)),
      );
    }

    final paymentNum = parseFormattedAmount(_paymentController.text) ?? 0;
    final durVal = int.tryParse(_durationValueController.text.trim());

    return PopScope(
      canPop: _currentStep == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _currentStep > 0) {
          _goToStep(_currentStep - 1);
        }
      },
      child: Scaffold(
        backgroundColor: isDark ? const Color(0xFF0F131A) : kJobFormBgLight,
        body: Column(
          children: [
            JobFormStepperHeader(
              currentStep: _currentStep,
              isEdit: _isEdit,
              onBack: _handleBack,
              onHelpTap: _showHelpDialog,
              onStepTap: (target) {
                if (target < _currentStep) {
                  _goToStep(target);
                } else if (target == 1 && _currentStep == 0 && _validateStep1()) {
                  _goToStep(1);
                }
              },
            ),
            Expanded(
              child: SingleChildScrollView(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_error != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.errorContainer.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              PhosphorIconsRegular.warningCircle,
                              size: 19,
                              color: Theme.of(context).colorScheme.error,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _error!,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (_currentStep == 0)
                      JobStepDetails(
                        titleController: _titleController,
                        descriptionController: _descriptionController,
                        professionId: _professionId,
                        regionId: _regionId,
                        districtId: _districtId,
                        location: _location,
                        existingImages: _existingImages,
                        pendingImages: _pendingImages,
                        removingImageIds: _removingImageIds,
                        onProfessionChanged: (v) => setState(() => _professionId = v),
                        onLocationRegionDistrictChanged: (r, d) => setState(() {
                          _regionId = r;
                          _districtId = d;
                        }),
                        onMapLocationChanged: (p) => setState(() => _location = p),
                        onPickImages: _pickImages,
                        onRemoveExistingImage: _removeExistingImage,
                        onRemovePendingImage: (f) => setState(() => _pendingImages.remove(f)),
                      )
                    else if (_currentStep == 1)
                      JobStepTerms(
                        jobType: _jobType,
                        paymentType: _paymentType,
                        durationUnit: _durationUnit,
                        durationValueController: _durationValueController,
                        paymentController: _paymentController,
                        extraConditionsController: _extraConditionsController,
                        startDate: _startDate,
                        workersNeeded: _workersNeeded,
                        urgent: _urgent,
                        professionId: _professionId,
                        regionId: _regionId,
                        onJobTypeChanged: _handleJobTypeChanged,
                        onPaymentTypeChanged: (v) => setState(() => _paymentType = v),
                        onDurationUnitChanged: (v) => setState(() => _durationUnit = v),
                        onPickStartDate: _pickStartDate,
                        onClearStartDate: () => setState(() => _startDate = null),
                        onWorkersChanged: (n) => setState(() => _workersNeeded = n),
                        onUrgentChanged: (v) => setState(() => _urgent = v),
                      )
                    else
                      JobStepReview(
                        isEdit: _isEdit,
                        title: _titleController.text.trim(),
                        description: _descriptionController.text.trim(),
                        extraConditions: _extraConditionsController.text,
                        professionId: _professionId,
                        regionId: _regionId,
                        districtId: _districtId,
                        location: _location,
                        jobType: _jobType,
                        paymentType: _paymentType,
                        paymentAmount: paymentNum,
                        durationValue: durVal,
                        durationUnit: _durationUnit,
                        startDate: _startDate,
                        workersNeeded: _workersNeeded,
                        urgent: _urgent,
                        existingImages: _existingImages,
                        pendingImages: _pendingImages,
                        paymentMethod: _paymentMethod,
                        onPaymentMethodChanged: (m) => setState(() => _paymentMethod = m),
                        onEditStep: _goToStep,
                      ),
                  ],
                ),
              ),
            ),
            // Pinned bottom navigation bar (always safely above system buttons)
            Container(
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF141820) : Colors.white,
                border: Border(
                  top: BorderSide(
                    color: isDark ? Colors.white10 : const Color(0xFFE7EDF6),
                  ),
                ),
              ),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: 50,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: kJobFormBlue,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _saving ? null : _handleNext,
                        child: _saving
                            ? Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                  ),
                                  if (_uploadingImages) ...[
                                    const SizedBox(width: 10),
                                    Text(
                                      context.l10n.uploadingPhotosStatus,
                                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                                    ),
                                  ],
                                ],
                              )
                            : Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (_currentStep == 2) ...[
                                    const Icon(PhosphorIconsFill.paperPlaneTilt, size: 18),
                                    const SizedBox(width: 8),
                                    Text(
                                      _isEdit
                                          ? "O'zgarishlarni saqlash"
                                          : (_createdJobId != null
                                              ? "Rasmlarni qayta yuklash"
                                              : "E'lonni joylashtirish"),
                                      style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                                    ),
                                  ] else ...[
                                    const Text(
                                      'Davom etish',
                                      style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                                    ),
                                    const SizedBox(width: 8),
                                    const Icon(Icons.arrow_forward_rounded, size: 18),
                                  ],
                                ],
                              ),
                      ),
                    ),
                    if (_currentStep > 0) ...[
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 46,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            backgroundColor: isDark
                                ? Colors.white.withValues(alpha: 0.04)
                                : const Color(0xFFF3F6FB),
                            foregroundColor: kJobFormBlue,
                            side: BorderSide(
                              color: isDark ? Colors.white12 : const Color(0xFFDBE4F2),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: _saving ? null : _handleBack,
                          icon: const Icon(Icons.arrow_back_rounded, size: 17),
                          label: const Text(
                            'Orqaga',
                            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
