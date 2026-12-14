import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../core/api_exception.dart';
import '../../core/app_assets.dart';
import '../../l10n/l10n_x.dart';
import '../../models/enums.dart';
import '../../state/core_providers.dart';
import '../../state/location_providers.dart';
import '../../widgets/language_switcher.dart';
import '../../widgets/password_field.dart';
import '../../widgets/telegram_link_waiting.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _phoneController = TextEditingController(text: '+998 ');
  final _passwordController = TextEditingController();

  final _firstNameFocus = FocusNode();
  final _lastNameFocus = FocusNode();
  final _phoneFocus = FocusNode();
  final _passwordFocus = FocusNode();

  UserRole _role = UserRole.worker;
  int? _regionId;
  int? _districtId;
  bool _acceptedTerms = true;
  bool _loading = false;
  String? _error;
  String? _telegramLinkUrl;

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _firstNameFocus.dispose();
    _lastNameFocus.dispose();
    _phoneFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  String _cleanPhone(String raw) => raw.replaceAll(RegExp(r'\s+'), '').trim();

  bool get _isPhoneComplete => RegExp(r'^\+998\d{9}$').hasMatch(_cleanPhone(_phoneController.text));

  int _passwordStrengthScore(String value) {
    if (value.isEmpty) return 0;
    var score = 0;
    if (value.length >= 6) score++;
    if (value.length >= 8) score++;
    if (RegExp(r'[0-9]').hasMatch(value) && RegExp(r'[A-Za-z]').hasMatch(value)) score++;
    if (RegExp(r'[A-Z]').hasMatch(value) || RegExp(r'[^A-Za-z0-9]').hasMatch(value)) score++;
    return score.clamp(1, 4);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_regionId == null || _districtId == null) {
      setState(() => _error = context.l10n.selectRegionDistrictError);
      return;
    }
    if (!_acceptedTerms) {
      setState(() => _error = 'Davom etish uchun foydalanish shartlariga rozilik bildiring');
      return;
    }

    final cleanPhone = _cleanPhone(_phoneController.text);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await ref.read(authRepositoryProvider).register(
            phone: cleanPhone,
            password: _passwordController.text,
            firstName: _firstNameController.text.trim(),
            lastName: _lastNameController.text.trim(),
            role: _role,
            regionId: _regionId!,
            districtId: _districtId!,
          );
      if (!mounted) return;
      if (result.telegramLinkUrl != null) {
        setState(() => _telegramLinkUrl = result.telegramLinkUrl);
      } else {
        context.push('/otp?phone=${Uri.encodeComponent(cleanPhone)}');
      }
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showLegalModal({required String title, required String body}) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: Theme.of(ctx).colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            Text(body, style: const TextStyle(fontSize: 13.5, height: 1.5)),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(context.l10n.commonClose),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _innerInputDecoration({String? hintText}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InputDecoration(
      isDense: true,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      errorBorder: InputBorder.none,
      focusedErrorBorder: InputBorder.none,
      contentPadding: const EdgeInsets.only(top: 1, bottom: 2),
      hintText: hintText,
      hintStyle: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
        color: isDark ? Colors.white38 : const Color(0xFF94A3B8),
      ),
      errorStyle: const TextStyle(fontSize: 10, height: 1.05),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgGradient = isDark
        ? const [Color(0xFF0F131A), Color(0xFF131B29)]
        : const [Color(0xFFF6F9FF), Color(0xFFEAF1FD)];

    final pwScore = _passwordStrengthScore(_passwordController.text);
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: bgGradient,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -75,
              top: 40,
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  color: const Color(0xFF0B4DBB).withValues(alpha: isDark ? 0.14 : 0.08),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  // Fits within normal mobile viewports (~650-780dp) without scrolling;
                  // distributes extra vertical breathing room cleanly when space is available,
                  // while allowing scrolling only if the keyboard is open or on tiny screens.
                  final extraGap = keyboardOpen
                      ? 0.0
                      : ((constraints.maxHeight - 648) / 8).clamp(0.0, 5.5);
                  final gap = 8.0 + extraGap;

                  return SingleChildScrollView(
                    physics: keyboardOpen || constraints.maxHeight < 640
                        ? const ClampingScrollPhysics()
                        : const NeverScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(14, 4, 14, keyboardOpen ? 16 : 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Combined Top Bar + Brand + Title + Craftsman Hero (fits compactly like mockup)
                        SizedBox(
                          height: 134,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Positioned(
                                right: -4,
                                top: 30,
                                bottom: -4,
                                child: Image.asset(
                                  AppAssets.loginHero,
                                  height: 112,
                                  fit: BoxFit.contain,
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Material(
                                        color: isDark
                                            ? const Color(0xFF1A2230)
                                            : Colors.white.withValues(alpha: 0.92),
                                        shape: const CircleBorder(),
                                        elevation: 1,
                                        shadowColor: Colors.black12,
                                        child: InkWell(
                                          customBorder: const CircleBorder(),
                                          onTap: () {
                                            if (_telegramLinkUrl != null) {
                                              setState(() => _telegramLinkUrl = null);
                                            } else if (context.canPop()) {
                                              context.pop();
                                            } else {
                                              context.go('/login');
                                            }
                                          },
                                          child: Padding(
                                            padding: const EdgeInsets.all(7),
                                            child: Icon(
                                              Icons.arrow_back_rounded,
                                              size: 18,
                                              color: isDark ? Colors.white : const Color(0xFF0F172A),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const LanguageSwitcher(),
                                    ],
                                  ),
                                  const SizedBox(height: 5),
                                  Padding(
                                    padding: const EdgeInsets.only(right: 116),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Container(
                                              width: 30,
                                              height: 30,
                                              padding: const EdgeInsets.all(2),
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius: BorderRadius.circular(8),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color: Colors.black.withValues(alpha: 0.06),
                                                    blurRadius: 6,
                                                    offset: const Offset(0, 2),
                                                  ),
                                                ],
                                              ),
                                              child: ClipRRect(
                                                borderRadius: BorderRadius.circular(6),
                                                child: Image.asset(AppAssets.logo, fit: BoxFit.contain),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Flexible(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    'Ishchi',
                                                    style: TextStyle(
                                                      fontSize: 16.5,
                                                      fontWeight: FontWeight.w800,
                                                      letterSpacing: -0.3,
                                                      height: 1.0,
                                                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                                                    ),
                                                  ),
                                                  Text(
                                                    'Ustalar va buyurtmachilar platformasi',
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      fontWeight: FontWeight.w500,
                                                      color: isDark ? Colors.white60 : const Color(0xFF64748B),
                                                    ),
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 5),
                                        Text(
                                          context.l10n.registerTitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 23,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: -0.5,
                                            height: 1.1,
                                            color: isDark ? Colors.white : const Color(0xFF0F172A),
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          "Ishchi platformasiga qo'shiling va imkoniyatlardan foydalaning",
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            height: 1.24,
                                            color: isDark ? Colors.white70 : const Color(0xFF475569),
                                          ),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        SizedBox(height: gap * 0.6),

                        if (_telegramLinkUrl != null)
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF171D28) : Colors.white,
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                color: isDark ? Colors.white10 : const Color(0xFFE2E8F0),
                              ),
                            ),
                            child: TelegramLinkWaiting(
                              phone: _cleanPhone(_phoneController.text),
                              linkUrl: _telegramLinkUrl!,
                              onLinked: () => context.go(
                                '/otp?phone=${Uri.encodeComponent(_cleanPhone(_phoneController.text))}',
                              ),
                            ),
                          )
                        else
                          Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Role Selector Card
                                Container(
                                  padding: const EdgeInsets.fromLTRB(11, 9, 11, 10),
                                  decoration: BoxDecoration(
                                    color: isDark ? const Color(0xFF171D28) : Colors.white,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color: isDark ? Colors.white10 : const Color(0xFFE2EAF6),
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF0F172A).withValues(alpha: isDark ? 0.3 : 0.04),
                                        blurRadius: 16,
                                        offset: const Offset(0, 6),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        context.l10n.registerAsQuestion,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                          color: isDark ? Colors.white : const Color(0xFF0F172A),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: _RoleChoiceCard(
                                              title: context.l10n.roleWorker,
                                              subtitle: 'Usta, mutaxassis, ijrochi',
                                              icon: PhosphorIconsRegular.hardHat,
                                              selected: _role == UserRole.worker,
                                              onTap: () => setState(() => _role = UserRole.worker),
                                            ),
                                          ),
                                          const SizedBox(width: 9),
                                          Expanded(
                                            child: _RoleChoiceCard(
                                              title: context.l10n.roleEmployer,
                                              subtitle: 'Buyurtmachi, kompaniya',
                                              icon: PhosphorIconsRegular.briefcase,
                                              selected: _role == UserRole.employer,
                                              onTap: () => setState(() => _role = UserRole.employer),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),

                                SizedBox(height: gap),

                                // First & Last Name Row directly on canvas with roomy stacked labels
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: _CompactFieldCard(
                                        label: context.l10n.firstNameFieldLabel,
                                        icon: PhosphorIconsRegular.user,
                                        focusNode: _firstNameFocus,
                                        child: TextFormField(
                                          controller: _firstNameController,
                                          focusNode: _firstNameFocus,
                                          textCapitalization: TextCapitalization.words,
                                          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                                          decoration: _innerInputDecoration(hintText: 'Ismingiz'),
                                          validator: (v) =>
                                              (v == null || v.trim().isEmpty) ? context.l10n.requiredFieldError : null,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: _CompactFieldCard(
                                        label: context.l10n.lastNameFieldLabel,
                                        icon: PhosphorIconsRegular.user,
                                        focusNode: _lastNameFocus,
                                        child: TextFormField(
                                          controller: _lastNameController,
                                          focusNode: _lastNameFocus,
                                          textCapitalization: TextCapitalization.words,
                                          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                                          decoration: _innerInputDecoration(hintText: 'Familiyangiz'),
                                          validator: (v) =>
                                              (v == null || v.trim().isEmpty) ? context.l10n.requiredFieldError : null,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),

                                SizedBox(height: gap),

                                // Phone Field Card with Live Valid Checkmark
                                _CompactFieldCard(
                                  label: context.l10n.phoneFieldLabel,
                                  icon: PhosphorIconsRegular.phone,
                                  focusNode: _phoneFocus,
                                  trailing: _isPhoneComplete
                                      ? const Icon(
                                          Icons.check_circle_outline_rounded,
                                          color: Color(0xFF16A34A),
                                          size: 20,
                                        )
                                      : null,
                                  child: TextFormField(
                                    controller: _phoneController,
                                    focusNode: _phoneFocus,
                                    keyboardType: TextInputType.phone,
                                    onChanged: (_) => setState(() {}),
                                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                                    decoration: _innerInputDecoration(hintText: '+998 90 123 45 67'),
                                    validator: (v) {
                                      final clean = _cleanPhone(v ?? '');
                                      return RegExp(r'^\+998\d{9}$').hasMatch(clean)
                                          ? null
                                          : context.l10n.phoneFormatError;
                                    },
                                  ),
                                ),

                                SizedBox(height: gap),

                                // Password Field Card + Live 4-Segment Strength Meter
                                _CompactFieldCard(
                                  label: context.l10n.passwordFieldLabel,
                                  icon: PhosphorIconsRegular.lockSimple,
                                  focusNode: _passwordFocus,
                                  child: PasswordField(
                                    controller: _passwordController,
                                    focusNode: _passwordFocus,
                                    labelText: context.l10n.passwordFieldLabel,
                                    onChanged: (_) => setState(() {}),
                                    validator: (v) =>
                                        (v == null || v.length < 6) ? context.l10n.passwordMinLengthError : null,
                                    decoration: _innerInputDecoration(hintText: 'Kamida 6 ta belgi'),
                                  ),
                                ),
                                const SizedBox(height: 5),
                                _PasswordStrengthBar(score: pwScore, hasInput: _passwordController.text.isNotEmpty),

                                SizedBox(height: gap),

                                // Region & District Inline Row (0 extra height growth when region is chosen)
                                _StyledRegionDistrictPicker(
                                  regionId: _regionId,
                                  districtId: _districtId,
                                  innerDecoration: _innerInputDecoration(),
                                  onChanged: (region, district) => setState(() {
                                    _regionId = region;
                                    _districtId = district;
                                    _error = null;
                                  }),
                                ),

                                SizedBox(height: gap * 0.85),

                                // Terms & Privacy Checkbox
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: Checkbox(
                                        value: _acceptedTerms,
                                        activeColor: const Color(0xFF0B4DBB),
                                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
                                        onChanged: (v) => setState(() {
                                          _acceptedTerms = v ?? false;
                                          _error = null;
                                        }),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text.rich(
                                        TextSpan(
                                          style: TextStyle(
                                            fontSize: 11.8,
                                            height: 1.28,
                                            color: isDark ? Colors.white70 : const Color(0xFF475569),
                                          ),
                                          children: [
                                            TextSpan(
                                              text: 'Foydalanish shartlari',
                                              style: const TextStyle(
                                                color: Color(0xFF0B4DBB),
                                                fontWeight: FontWeight.w700,
                                              ),
                                              recognizer: TapGestureRecognizer()
                                                ..onTap = () => _showLegalModal(
                                                      title: 'Foydalanish shartlari',
                                                      body:
                                                          "Ishchi platformasi ish beruvchilar va ustalarni bevosita bog'laydi. E'lon va profil ma'lumotlari haqqoniy bo'lishi, boshqa foydalanuvchilarga hurmat bilan munosabatda bo'lishi shart.",
                                                    ),
                                            ),
                                            const TextSpan(text: ' va '),
                                            TextSpan(
                                              text: 'Maxfiylik siyosati',
                                              style: const TextStyle(
                                                color: Color(0xFF0B4DBB),
                                                fontWeight: FontWeight.w700,
                                              ),
                                              recognizer: TapGestureRecognizer()
                                                ..onTap = () => _showLegalModal(
                                                      title: 'Maxfiylik siyosati',
                                                      body:
                                                          "Sizning telefon raqamingiz, rasmlaringiz va shaxsiy ma'lumotlaringiz shifrlangan holda saqlanadi hamda ruxsatingizsiz uchinchi shaxslarga berilmaydi.",
                                                    ),
                                            ),
                                            const TextSpan(text: ' bilan tanishdim va roziman'),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),

                                if (_error != null) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    _error!,
                                    style: TextStyle(color: cs.error, fontSize: 12, fontWeight: FontWeight.w600),
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],

                                SizedBox(height: gap),

                                // Primary Gradient Submit CTA
                                Container(
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [Color(0xFF1D63DC), Color(0xFF0B4DBB)],
                                      begin: Alignment.centerLeft,
                                      end: Alignment.centerRight,
                                    ),
                                    borderRadius: BorderRadius.circular(14),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF0B4DBB).withValues(alpha: 0.28),
                                        blurRadius: 12,
                                        offset: const Offset(0, 5),
                                      ),
                                    ],
                                  ),
                                  child: ElevatedButton(
                                    onPressed: _loading ? null : _submit,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.transparent,
                                      shadowColor: Colors.transparent,
                                      foregroundColor: Colors.white,
                                      minimumSize: const Size.fromHeight(46),
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                    ),
                                    child: _loading
                                        ? const SizedBox(
                                            height: 20,
                                            width: 20,
                                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                          )
                                        : Row(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  context.l10n.registerTitle,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              const Icon(Icons.arrow_forward_rounded, size: 18),
                                            ],
                                          ),
                                  ),
                                ),

                                SizedBox(height: gap * 0.85),

                                Row(
                                  children: [
                                    Expanded(
                                      child: Divider(
                                        height: 1,
                                        color: isDark ? Colors.white12 : const Color(0xFFCBD5E1),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 10),
                                      child: Text(
                                        'Yoki',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: isDark ? Colors.white54 : const Color(0xFF64748B),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: Divider(
                                        height: 1,
                                        color: isDark ? Colors.white12 : const Color(0xFFCBD5E1),
                                      ),
                                    ),
                                  ],
                                ),

                                SizedBox(height: gap * 0.85),

                                // Bottom Login Link Button
                                OutlinedButton(
                                  onPressed: () {
                                    if (context.canPop()) {
                                      context.pop();
                                    } else {
                                      context.go('/login');
                                    }
                                  },
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size.fromHeight(42),
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    side: BorderSide(
                                      color: isDark ? Colors.white12 : const Color(0xFFD5E0F2),
                                    ),
                                    backgroundColor: isDark ? const Color(0xFF1A2230) : Colors.white.withValues(alpha: 0.9),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        PhosphorIconsRegular.user,
                                        size: 16,
                                        color: isDark ? Colors.white70 : const Color(0xFF475569),
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          'Allaqachon hisobingiz bormi? ',
                                          maxLines: 1,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                            color: isDark ? Colors.white70 : const Color(0xFF334155),
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      Text(
                                        context.l10n.loginAction,
                                        maxLines: 1,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF0B4DBB),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      const Icon(Icons.arrow_forward_rounded, size: 15, color: Color(0xFF0B4DBB)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Crisp, roomy input container with stacked top caption and compact leading icon.
class _CompactFieldCard extends StatelessWidget {
  const _CompactFieldCard({
    required this.label,
    required this.icon,
    required this.child,
    this.focusNode,
    this.trailing,
  });

  final String label;
  final IconData icon;
  final Widget child;
  final FocusNode? focusNode;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: focusNode?.requestFocus,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF171D28) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isDark ? Colors.white12 : const Color(0xFFD5E0F2),
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0F172A).withValues(alpha: isDark ? 0.25 : 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 18,
              color: isDark ? Colors.white70 : const Color(0xFF475569),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      height: 1.1,
                      color: isDark ? Colors.white54 : const Color(0xFF64748B),
                    ),
                  ),
                  child,
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 6),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}

class _RoleChoiceCard extends StatelessWidget {
  const _RoleChoiceCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(
                  colors: [Color(0xFF1D63DC), Color(0xFF0B4DBB)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          color: selected ? null : (isDark ? const Color(0xFF1E2532) : const Color(0xFFF8FAFC)),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: selected
                ? const Color(0xFF0B4DBB)
                : (isDark ? Colors.white12 : const Color(0xFFDCE5F2)),
            width: selected ? 1.4 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: const Color(0xFF0B4DBB).withValues(alpha: 0.22),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: selected
                    ? Colors.white.withValues(alpha: 0.2)
                    : (isDark ? Colors.white10 : Colors.white),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                icon,
                size: 17,
                color: selected ? Colors.white : (isDark ? Colors.white70 : const Color(0xFF334155)),
              ),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                      color: selected ? Colors.white : (isDark ? Colors.white : const Color(0xFF0F172A)),
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 9.8,
                      color: selected
                          ? Colors.white.withValues(alpha: 0.88)
                          : (isDark ? Colors.white60 : const Color(0xFF64748B)),
                    ),
                  ),
                ],
              ),
            ),
            if (selected)
              const Padding(
                padding: EdgeInsets.only(left: 3),
                child: Icon(Icons.check_circle, color: Colors.white, size: 16),
              ),
          ],
        ),
      ),
    );
  }
}

class _PasswordStrengthBar extends StatelessWidget {
  const _PasswordStrengthBar({required this.score, required this.hasInput});

  final int score;
  final bool hasInput;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final (label, color) = !hasInput
        ? ('Kamida 6 ta belgi', isDark ? Colors.white54 : const Color(0xFF64748B))
        : switch (score) {
            <= 1 => ('Kuchsiz parol', const Color(0xFFDC2626)),
            2 => ("O'rtacha parol", const Color(0xFFD97706)),
            3 => ('Yaxshi parol', const Color(0xFF2563EB)),
            _ => ('Kuchli parol', const Color(0xFF16A34A)),
          };

    return Row(
      children: [
        Expanded(
          child: Row(
            children: List.generate(4, (idx) {
              final active = hasInput && idx < score;
              return Expanded(
                child: Container(
                  height: 3.5,
                  margin: EdgeInsets.only(right: idx < 3 ? 5 : 0),
                  decoration: BoxDecoration(
                    color: active ? color : (isDark ? Colors.white12 : const Color(0xFFDCE5F2)),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(width: 8),
        Icon(
          score >= 3 && hasInput ? Icons.verified_user_outlined : Icons.shield_outlined,
          size: 13,
          color: color,
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color),
        ),
      ],
    );
  }
}

class _StyledRegionDistrictPicker extends ConsumerWidget {
  const _StyledRegionDistrictPicker({
    required this.regionId,
    required this.districtId,
    required this.innerDecoration,
    required this.onChanged,
  });

  final int? regionId;
  final int? districtId;
  final InputDecoration innerDecoration;
  final void Function(int? regionId, int? districtId) onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final regionsAsync = ref.watch(regionsProvider);
    final regionWidget = _CompactFieldCard(
      label: context.l10n.regionFieldLabel,
      icon: PhosphorIconsRegular.mapPin,
      child: regionsAsync.when(
        data: (regions) => DropdownButtonFormField<int>(
          value: regionId,
          isExpanded: true,
          isDense: true,
          decoration: innerDecoration.copyWith(hintText: 'Tanlang'),
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).brightness == Brightness.dark ? Colors.white : const Color(0xFF0F172A),
          ),
          items: regions
              .map((r) => DropdownMenuItem(value: r.id, child: Text(r.name, overflow: TextOverflow.ellipsis)))
              .toList(),
          onChanged: (value) => onChanged(value, null),
        ),
        loading: () => const Padding(
          padding: EdgeInsets.symmetric(vertical: 6),
          child: LinearProgressIndicator(minHeight: 2),
        ),
        error: (e, _) => Text(context.l10n.regionsLoadError(e.toString()), maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );

    if (regionId == null) return regionWidget;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: regionWidget),
        const SizedBox(width: 10),
        Expanded(
          child: _CompactFieldCard(
            label: context.l10n.districtFieldLabel,
            icon: PhosphorIconsRegular.buildings,
            child: Consumer(
              builder: (context, ref, _) {
                final districtsAsync = ref.watch(districtsProvider(regionId!));
                return districtsAsync.when(
                  data: (districts) => DropdownButtonFormField<int>(
                    value: districts.any((d) => d.id == districtId) ? districtId : null,
                    isExpanded: true,
                    isDense: true,
                    decoration: innerDecoration.copyWith(hintText: 'Tanlang'),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.white
                          : const Color(0xFF0F172A),
                    ),
                    items: districts
                        .map((d) => DropdownMenuItem(value: d.id, child: Text(d.name, overflow: TextOverflow.ellipsis)))
                        .toList(),
                    onChanged: (value) => onChanged(regionId, value),
                  ),
                  loading: () => const Padding(
                    padding: EdgeInsets.symmetric(vertical: 6),
                    child: LinearProgressIndicator(minHeight: 2),
                  ),
                  error: (e, _) =>
                      Text(context.l10n.districtsLoadError(e.toString()), maxLines: 1, overflow: TextOverflow.ellipsis),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
