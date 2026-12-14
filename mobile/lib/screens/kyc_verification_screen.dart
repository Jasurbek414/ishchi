import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../core/api_exception.dart';
import '../models/kyc_status.dart';
import '../state/core_providers.dart';
import '../state/kyc_providers.dart';
import '../state/profile_provider.dart';
import '../widgets/async_view.dart';

class KycVerificationScreen extends ConsumerStatefulWidget {
  const KycVerificationScreen({super.key});

  @override
  ConsumerState<KycVerificationScreen> createState() => _KycVerificationScreenState();
}

class _KycVerificationScreenState extends ConsumerState<KycVerificationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameCtrl = TextEditingController();
  final _docNumberCtrl = TextEditingController();

  String _documentType = 'ID_CARD';
  File? _passportFront;
  File? _passportBack;
  File? _selfie;

  bool _initialized = false;
  bool _submitting = false;
  bool _editingRejected = false;
  final ImagePicker _picker = ImagePicker();

  @override
  void dispose() {
    _fullNameCtrl.dispose();
    _docNumberCtrl.dispose();
    super.dispose();
  }

  void _seedDefaults(KycStatusModel kyc) {
    if (_initialized) return;
    _initialized = true;
    _fullNameCtrl.text = kyc.fullName;
    if (kyc.documentNumber != null && kyc.documentNumber!.isNotEmpty) {
      _docNumberCtrl.text = kyc.documentNumber!;
    }
    _documentType = kyc.documentType;
  }

  Future<void> _pickPhoto({
    required ValueChanged<File?> onPicked,
    bool preferFrontCamera = false,
  }) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFE6EEFD),
                  child: Icon(Icons.camera_alt_rounded, color: Color(0xFF0B4DBB)),
                ),
                title: const Text('Kamera orqali rasmga olish', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(preferFrontCamera ? 'Old kamera bilan aniq selfie tushiring' : 'Hujjat aniq va yorug‘ ko‘rinsin'),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
              const SizedBox(height: 6),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFF1F5F9),
                  child: Icon(Icons.photo_library_rounded, color: Color(0xFF334155)),
                ),
                title: const Text('Galereyadan tanlash', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('Saqlangan rasm faylini tanlang'),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null) return;

    try {
      final picked = await _picker.pickImage(
        source: source,
        preferredCameraDevice: preferFrontCamera ? CameraDevice.front : CameraDevice.rear,
        imageQuality: 85,
        maxWidth: 1600,
      );
      if (picked != null && mounted) {
        setState(() => onPicked(File(picked.path)));
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Rasmni tanlashda xatolik yuz berdi. Ruxsatlarni tekshiring.')),
      );
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_passportFront == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pasport yoki ID karta old tomonini yuklang')),
      );
      return;
    }
    if (_selfie == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Hujjat bilan tushilgan selfie rasmini yuklang')),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      await ref.read(kycRepositoryProvider).submit(
            documentType: _documentType,
            documentNumber: _docNumberCtrl.text.trim(),
            fullName: _fullNameCtrl.text.trim(),
            passportFrontPath: _passportFront!.path,
            passportBackPath: _passportBack?.path,
            selfiePath: _selfie!.path,
          );
      if (!mounted) return;
      setState(() {
        _editingRejected = false;
        _passportFront = null;
        _passportBack = null;
        _selfie = null;
      });
      ref.invalidate(kycStatusProvider);
      ref.invalidate(profileProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Hujjatlaringiz tekshiruvga yuborildi!'),
          backgroundColor: Color(0xFF16A34A),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.message : 'Yuborishda xatolik yuz berdi';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: const Color(0xFFDC2626)),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final kycAsync = ref.watch(kycStatusProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomPad = MediaQuery.viewPaddingOf(context).bottom;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Shaxsni tasdiqlash (KYC)', style: TextStyle(fontWeight: FontWeight.w800)),
        centerTitle: false,
      ),
      body: SafeArea(
        top: false,
        child: AsyncView(
          value: kycAsync,
          onRetry: () => ref.invalidate(kycStatusProvider),
          data: (kyc) {
            _seedDefaults(kyc);
            final showForm = kyc.isNotSubmitted || (kyc.isRejected && _editingRejected);

            return RefreshIndicator(
              onRefresh: () async => ref.refresh(kycStatusProvider.future),
              child: ListView(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 28 + bottomPad),
                children: [
                  _StatusHeroCard(kyc: kyc, isDark: isDark),
                  const SizedBox(height: 16),
                  if (kyc.isApproved) ...[
                    _ApprovedBenefitsCard(kyc: kyc, isDark: isDark),
                    if (kyc.hasPassportFront || kyc.hasSelfie) ...[
                      const SizedBox(height: 16),
                      _SubmittedDocsSummary(kyc: kyc, isDark: isDark),
                    ],
                  ] else if (kyc.isPending) ...[
                    _SubmittedDocsSummary(kyc: kyc, isDark: isDark),
                    const SizedBox(height: 14),
                    _SecurityNoticeCard(isDark: isDark),
                  ] else if (kyc.isRejected && !_editingRejected) ...[
                    _RejectionReasonCard(
                      reason: kyc.rejectionReason ?? 'Hujjatlar talabga javob bermadi',
                      isDark: isDark,
                    ),
                    const SizedBox(height: 14),
                    if (kyc.hasPassportFront || kyc.hasSelfie) ...[
                      _SubmittedDocsSummary(kyc: kyc, isDark: isDark),
                      const SizedBox(height: 16),
                    ],
                    SizedBox(
                      height: 50,
                      child: FilledButton.icon(
                        onPressed: () => setState(() => _editingRejected = true),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF0B4DBB),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text(
                          'Hujjatlarni qayta topshirish',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                  if (showForm) ...[
                    if (kyc.isRejected && kyc.rejectionReason != null) ...[
                      _RejectionReasonCard(reason: kyc.rejectionReason!, isDark: isDark),
                      const SizedBox(height: 14),
                    ],
                    _buildForm(kyc, isDark),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildForm(KycStatusModel kyc, bool isDark) {
    final surface = isDark ? const Color(0xFF171E2E) : Colors.white;
    final border = isDark ? Colors.white12 : const Color(0xFFE2E8F0);

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '1. Shaxsiy va hujjat ma’lumotlari',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _DocTypeOption(
                        label: 'ID karta',
                        icon: PhosphorIconsRegular.identificationBadge,
                        selected: _documentType == 'ID_CARD',
                        isDark: isDark,
                        onTap: () => setState(() => _documentType = 'ID_CARD'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _DocTypeOption(
                        label: 'Biometrik pasport',
                        icon: PhosphorIconsRegular.bookOpen,
                        selected: _documentType == 'PASSPORT',
                        isDark: isDark,
                        onTap: () => setState(() => _documentType = 'PASSPORT'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _fullNameCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: 'Hujjatdagi F.I.Sh *',
                    hintText: 'Masalan: Aliyev Jasurbek Karimovich',
                    prefixIcon: const Icon(PhosphorIconsRegular.user),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
                  ),
                  validator: (v) => (v == null || v.trim().length < 3) ? 'To‘liq ism-familiyani kiriting' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _docNumberCtrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    labelText: 'Seriya va raqami (ixtiyoriy)',
                    hintText: 'Masalan: AD 1234567',
                    prefixIcon: const Icon(PhosphorIconsRegular.hash),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '2. Hujjat va selfie rasmlari',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  'Rasmlar faqat xavfsiz tekshiruv uchun saqlanadi va boshqa foydalanuvchilarga ko‘rinmaydi.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: isDark ? Colors.white60 : const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _PhotoUploadTile(
                        title: _documentType == 'ID_CARD' ? 'ID karta (Oldi) *' : 'Pasport (Asosiy) *',
                        subtitle: 'Yuz va seriya aniq ko‘rinsin',
                        file: _passportFront,
                        icon: PhosphorIconsRegular.identificationCard,
                        isDark: isDark,
                        onPick: () => _pickPhoto(onPicked: (f) => _passportFront = f),
                        onRemove: () => setState(() => _passportFront = null),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _PhotoUploadTile(
                        title: _documentType == 'ID_CARD' ? 'ID karta (Orqasi)' : 'Propiska sahifasi',
                        subtitle: _documentType == 'ID_CARD' ? 'Orqa tomoni rasmi' : 'Ixtiyoriy sahifa',
                        file: _passportBack,
                        icon: PhosphorIconsRegular.creditCard,
                        isDark: isDark,
                        onPick: () => _pickPhoto(onPicked: (f) => _passportBack = f),
                        onRemove: () => setState(() => _passportBack = null),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _SelfieUploadCard(
                  file: _selfie,
                  isDark: isDark,
                  onPick: () => _pickPhoto(
                    onPicked: (f) => _selfie = f,
                    preferFrontCamera: true,
                  ),
                  onRemove: () => setState(() => _selfie = null),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _SecurityNoticeCard(isDark: isDark),
          const SizedBox(height: 18),
          SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: _submitting ? null : _submit,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF0B4DBB),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: _submitting
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                    )
                  : const Text(
                      'Tekshiruvga yuborish',
                      style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusHeroCard extends StatelessWidget {
  const _StatusHeroCard({required this.kyc, required this.isDark});

  final KycStatusModel kyc;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, IconData icon, String title, String subtitle) = switch (true) {
      _ when kyc.isApproved => (
          isDark ? const Color(0xFF064E3B).withValues(alpha: 0.4) : const Color(0xFFECFDF5),
          const Color(0xFF059669),
          Icons.verified_rounded,
          'Shaxsingiz tasdiqlangan',
          'Profilingizda rasmiy tasdiq belgisi faol. Foydalanuvchilar sizga ko‘proq ishonadi.',
        ),
      _ when kyc.isPending => (
          isDark ? const Color(0xFF78350F).withValues(alpha: 0.35) : const Color(0xFFFFFBEB),
          const Color(0xFFD97706),
          Icons.hourglass_top_rounded,
          'Hujjatlar tekshirilmoqda',
          'Administrator hujjatlaringizni ko‘rib chiqmoqda. Natija haqida push-xabar keladi.',
        ),
      _ when kyc.isRejected => (
          isDark ? const Color(0xFF7F1D1D).withValues(alpha: 0.35) : const Color(0xFFFEF2F2),
          const Color(0xFFDC2626),
          Icons.error_outline_rounded,
          'Tasdiqlash rad etildi',
          'Quyidagi sababni tuzatib, hujjatlarni qaytadan yuborishingiz mumkin.',
        ),
      _ => (
          isDark ? const Color(0xFF1E3A8A).withValues(alpha: 0.35) : const Color(0xFFEFF6FF),
          const Color(0xFF0B4DBB),
          Icons.verified_user_outlined,
          'To‘liq identifikatsiya (KYC)',
          kyc.starsEnabled && kyc.verificationBonusStars > 0
              ? 'Shaxsingizni tasdiqlang, ko‘k belgi oling va +${kyc.verificationBonusStars} ta yulduzcha bonusiga ega bo‘ling!'
              : 'Shaxsingizni tasdiqlab, profilingizga rasmiy ishonch belgisini oling.',
        ),
    };

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: fg.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: fg.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: fg, size: 26),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: fg)),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.38,
                    color: isDark ? Colors.white70 : const Color(0xFF334155),
                  ),
                ),
                if (kyc.submittedAt != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Yuborilgan: ${DateFormat('dd.MM.yyyy HH:mm').format(kyc.submittedAt!.toLocal())}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white54 : const Color(0xFF64748B),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ApprovedBenefitsCard extends StatelessWidget {
  const _ApprovedBenefitsCard({required this.kyc, required this.isDark});

  final KycStatusModel kyc;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final surface = isDark ? const Color(0xFF171E2E) : Colors.white;
    final border = isDark ? Colors.white12 : const Color(0xFFE2E8F0);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Tasdiqlangan profil afzalliklari', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
          const SizedBox(height: 10),
          _benefitRow(Icons.verified_rounded, 'Profil va e’lonlarda rasmiy ko‘k belgi', const Color(0xFF0B4DBB)),
          const SizedBox(height: 8),
          _benefitRow(Icons.handshake_outlined, 'Buyurtmachilar va ustalar orasida yuqori ishonch', const Color(0xFF059669)),
          if (kyc.starsEnabled && kyc.verificationBonusStars > 0) ...[
            const SizedBox(height: 8),
            _benefitRow(
              Icons.star_rounded,
              'Identifikatsiya bonusi (+${kyc.verificationBonusStars} yulduzcha) hisobingizga o‘tkazilgan',
              const Color(0xFFD97706),
            ),
          ],
        ],
      ),
    );
  }

  Widget _benefitRow(IconData icon, String text, Color color) {
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500))),
      ],
    );
  }
}

class _RejectionReasonCard extends StatelessWidget {
  const _RejectionReasonCard({required this.reason, required this.isDark});

  final String reason;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF7F1D1D).withValues(alpha: 0.28) : const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.info_outline_rounded, size: 17, color: Color(0xFFDC2626)),
              SizedBox(width: 6),
              Text(
                'Rad etish sababi',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: Color(0xFFDC2626)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(reason, style: const TextStyle(fontSize: 13.5, height: 1.4)),
        ],
      ),
    );
  }
}

class _SubmittedDocsSummary extends ConsumerWidget {
  const _SubmittedDocsSummary({required this.kyc, required this.isDark});

  final KycStatusModel kyc;
  final bool isDark;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surface = isDark ? const Color(0xFF171E2E) : Colors.white;
    final border = isDark ? Colors.white12 : const Color(0xFFE2E8F0);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Yuborilgan ma’lumotlar', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
          const SizedBox(height: 10),
          _kv('F.I.Sh', kyc.fullName),
          _kv('Hujjat turi', kyc.documentType == 'PASSPORT' ? 'Biometrik pasport' : 'ID karta'),
          if (kyc.documentNumber != null && kyc.documentNumber!.isNotEmpty)
            _kv('Hujjat raqami', kyc.documentNumber!),
          const SizedBox(height: 10),
          Row(
            children: [
              if (kyc.hasPassportFront)
                Expanded(child: _PrivateDocThumb(slot: 'front', label: 'Oldi', isDark: isDark)),
              if (kyc.hasPassportBack) ...[
                const SizedBox(width: 8),
                Expanded(child: _PrivateDocThumb(slot: 'back', label: 'Orqasi', isDark: isDark)),
              ],
              if (kyc.hasSelfie) ...[
                const SizedBox(width: 8),
                Expanded(child: _PrivateDocThumb(slot: 'selfie', label: 'Selfie', isDark: isDark)),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _kv(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Text('$k: ', style: const TextStyle(fontSize: 13, color: Color(0xFF64748B))),
          Expanded(
            child: Text(
              v,
              textAlign: TextAlign.end,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _PrivateDocThumb extends ConsumerStatefulWidget {
  const _PrivateDocThumb({required this.slot, required this.label, required this.isDark});

  final String slot;
  final String label;
  final bool isDark;

  @override
  ConsumerState<_PrivateDocThumb> createState() => _PrivateDocThumbState();
}

class _PrivateDocThumbState extends ConsumerState<_PrivateDocThumb> {
  late final Future<Uint8List> _future = ref.read(kycRepositoryProvider).fetchDocumentBytes(widget.slot);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: widget.isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          SizedBox(
            height: 82,
            width: double.infinity,
            child: FutureBuilder<Uint8List>(
              future: _future,
              builder: (context, snap) {
                if (snap.hasData) {
                  return Image.memory(snap.data!, fit: BoxFit.cover);
                }
                if (snap.hasError) {
                  return const Center(child: Icon(Icons.broken_image_outlined, size: 22));
                }
                return const Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)));
              },
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 4),
            color: widget.isDark ? Colors.white10 : const Color(0xFFF8FAFC),
            child: Text(
              widget.label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _DocTypeOption extends StatelessWidget {
  const _DocTypeOption({
    required this.label,
    required this.icon,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = selected
        ? (isDark ? const Color(0xFF1E3A8A).withValues(alpha: 0.45) : const Color(0xFFE6EEFD))
        : (isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC));
    final fg = selected ? const Color(0xFF0B4DBB) : (isDark ? Colors.white70 : const Color(0xFF475569));

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? const Color(0xFF0B4DBB) : (isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17, color: fg),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: fg),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhotoUploadTile extends StatelessWidget {
  const _PhotoUploadTile({
    required this.title,
    required this.subtitle,
    required this.file,
    required this.icon,
    required this.isDark,
    required this.onPick,
    required this.onRemove,
  });

  final String title;
  final String subtitle;
  final File? file;
  final IconData icon;
  final bool isDark;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onPick,
      child: Container(
        height: 138,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: file != null ? const Color(0xFF16A34A) : (isDark ? Colors.white12 : const Color(0xFFCBD5E1)),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: file != null
            ? Stack(
                fit: StackFit.expand,
                children: [
                  Image.file(file!, fit: BoxFit.cover),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: InkWell(
                      onTap: onRemove,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                        child: const Icon(Icons.close, size: 14, color: Colors.white),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      color: Colors.black54,
                      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              )
            : Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 28, color: const Color(0xFF0B4DBB)),
                    const SizedBox(height: 8),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: isDark ? Colors.white54 : const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _SelfieUploadCard extends StatelessWidget {
  const _SelfieUploadCard({
    required this.file,
    required this.isDark,
    required this.onPick,
    required this.onRemove,
  });

  final File? file;
  final bool isDark;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onPick,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: file != null ? const Color(0xFF16A34A) : (isDark ? Colors.white12 : const Color(0xFFCBD5E1)),
          ),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 68,
                height: 68,
                child: file != null
                    ? Image.file(file!, fit: BoxFit.cover)
                    : Container(
                        color: const Color(0xFFE6EEFD),
                        child: const Icon(PhosphorIconsRegular.userFocus, size: 30, color: Color(0xFF0B4DBB)),
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Hujjat bilan Selfie *',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    file != null
                        ? 'Selfie tanlandi. Almashtirish uchun bosing.'
                        : 'Pasport yoki ID kartani qo‘lingizda tutgan holda yuzingiz aniq ko‘rinadigan selfie oling.',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.32,
                      color: isDark ? Colors.white60 : const Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
            if (file != null)
              IconButton(
                onPressed: onRemove,
                icon: const Icon(Icons.close_rounded, color: Color(0xFFEF4444)),
              )
            else
              const Icon(Icons.add_a_photo_outlined, color: Color(0xFF0B4DBB)),
          ],
        ),
      ),
    );
  }
}

class _SecurityNoticeCard extends StatelessWidget {
  const _SecurityNoticeCard({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.lock_outline_rounded, size: 18, color: Color(0xFF0B4DBB)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Hujjatlaringiz shifrlangan himoyalangan kanal orqali uzatiladi va faqat shaxsni tasdiqlash uchun administrator tomonidan ko‘riladi.',
              style: TextStyle(
                fontSize: 12,
                height: 1.38,
                color: isDark ? Colors.white60 : const Color(0xFF475569),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
