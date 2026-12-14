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

  InputDecoration _fieldDecoration({
    required BuildContext context,
    required String labelText,
    String? hintText,
    Widget? prefixIcon,
    Widget? suffixIcon,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? Colors.white12 : const Color(0xFFDCE5F2);
    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: isDark ? const Color(0xFF1E2532) : Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFF0B4DBB), width: 1.7),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Theme.of(context).colorScheme.error),
      ),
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
              top: 68,
              child: Container(
                width: 245,
                height: 245,
                decoration: BoxDecoration(
                  color: const Color(0xFF0B4DBB).withValues(alpha: isDark ? 0.14 : 0.08),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            SafeArea(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 20 + MediaQuery.paddingOf(context).bottom),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Top Bar: Back + Language Switcher
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Material(
                          color: isDark ? const Color(0xFF1A2230) : Colors.white.withValues(alpha: 0.9),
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
                              padding: const EdgeInsets.all(9),
                              child: Icon(
                                Icons.arrow_back_rounded,
                                size: 20,
                                color: isDark ? Colors.white : const Color(0xFF0F172A),
                              ),
                            ),
                          ),
                        ),
                        const LanguageSwitcher(),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Hero Header matching LoginScreen
                    SizedBox(
                      height: 158,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned(
                            right: -8,
                            bottom: 0,
                            top: 0,
                            child: Image.asset(
                              AppAssets.loginHero,
                              height: 162,
                              fit: BoxFit.contain,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(right: 132),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 38,
                                      height: 38,
                                      padding: const EdgeInsets.all(2),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(10),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withValues(alpha: 0.06),
                                            blurRadius: 8,
                                            offset: const Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: Image.asset(AppAssets.logo, fit: BoxFit.contain),
                                      ),
                                    ),
                                    const SizedBox(width: 9),
                                    Flexible(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Ishchi',
                                            style: TextStyle(
                                              fontSize: 19,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: -0.4,
                                              height: 1.05,
                                              color: isDark ? Colors.white : const Color(0xFF0F172A),
                                            ),
                                          ),
                                          Text(
                                            'Ustalar va buyurtmachilar platformasi',
                                            style: TextStyle(
                                              fontSize: 10.5,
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
                                const SizedBox(height: 10),
                                Text(
                                  context.l10n.registerTitle,
                                  style: TextStyle(
                                    fontSize: 25,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: -0.6,
                                    height: 1.1,
                                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  "Ishchi platformasiga qo'shiling va imkoniyatlardan foydalaning",
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    height: 1.32,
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
                    ),

                    const SizedBox(height: 6),

                    if (_telegramLinkUrl != null)
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF171D28) : Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: isDark ? Colors.white10 : const Color(0xFFE6ECF6),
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
                      Container(
                        padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF171D28) : Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: isDark ? Colors.white10 : const Color(0xFFE6ECF6),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF0F172A).withValues(alpha: isDark ? 0.35 : 0.06),
                              blurRadius: 24,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                context.l10n.registerAsQuestion,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(height: 10),

                              // 2-Column Role Selector Cards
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
                                  const SizedBox(width: 10),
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
                              const SizedBox(height: 14),

                              // First + Last Name Row
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: _firstNameController,
                                      textCapitalization: TextCapitalization.words,
                                      decoration: _fieldDecoration(
                                        context: context,
                                        labelText: context.l10n.firstNameFieldLabel,
                                        prefixIcon: Icon(
                                          PhosphorIconsRegular.user,
                                          size: 19,
                                          color: isDark ? Colors.white70 : const Color(0xFF475569),
                                        ),
                                      ),
                                      validator: (v) =>
                                          (v == null || v.trim().isEmpty) ? context.l10n.requiredFieldError : null,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: TextFormField(
                                      controller: _lastNameController,
                                      textCapitalization: TextCapitalization.words,
                                      decoration: _fieldDecoration(
                                        context: context,
                                        labelText: context.l10n.lastNameFieldLabel,
                                        prefixIcon: Icon(
                                          PhosphorIconsRegular.user,
                                          size: 19,
                                          color: isDark ? Colors.white70 : const Color(0xFF475569),
                                        ),
                                      ),
                                      validator: (v) =>
                                          (v == null || v.trim().isEmpty) ? context.l10n.requiredFieldError : null,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),

                              // Phone Field with Live Valid Checkmark
                              TextFormField(
                                controller: _phoneController,
                                keyboardType: TextInputType.phone,
                                onChanged: (_) => setState(() {}),
                                style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
                                decoration: _fieldDecoration(
                                  context: context,
                                  labelText: context.l10n.phoneFieldLabel,
                                  hintText: '+998 90 123 45 67',
                                  prefixIcon: Icon(
                                    PhosphorIconsRegular.phone,
                                    size: 19,
                                    color: isDark ? Colors.white70 : const Color(0xFF475569),
                                  ),
                                  suffixIcon: _isPhoneComplete
                                      ? const Icon(Icons.check_circle_outline_rounded, color: Color(0xFF16A34A), size: 22)
                                      : null,
                                ),
                                validator: (v) {
                                  final clean = _cleanPhone(v ?? '');
                                  return RegExp(r'^\+998\d{9}$').hasMatch(clean)
                                      ? null
                                      : context.l10n.phoneFormatError;
                                },
                              ),
                              const SizedBox(height: 12),

                              // Password Field + Live 4-segment Strength Meter
                              PasswordField(
                                controller: _passwordController,
                                labelText: context.l10n.passwordFieldLabel,
                                onChanged: (_) => setState(() {}),
                                validator: (v) =>
                                    (v == null || v.length < 6) ? context.l10n.passwordMinLengthError : null,
                                prefixIcon: Icon(
                                  PhosphorIconsRegular.lockSimple,
                                  size: 19,
                                  color: isDark ? Colors.white70 : const Color(0xFF475569),
                                ),
                                decoration: _fieldDecoration(
                                  context: context,
                                  labelText: context.l10n.passwordFieldLabel,
                                ),
                              ),
                              if (_passwordController.text.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                _PasswordStrengthBar(score: pwScore),
                              ],
                              const SizedBox(height: 12),

                              // Region & District Picker Styled Cleanly
                              _StyledRegionDistrictPicker(
                                regionId: _regionId,
                                districtId: _districtId,
                                decorationBuilder: (label, icon) => _fieldDecoration(
                                  context: context,
                                  labelText: label,
                                  prefixIcon: Icon(
                                    icon,
                                    size: 19,
                                    color: isDark ? Colors.white70 : const Color(0xFF475569),
                                  ),
                                ),
                                onChanged: (region, district) => setState(() {
                                  _regionId = region;
                                  _districtId = district;
                                  _error = null;
                                }),
                              ),
                              const SizedBox(height: 10),

                              // Terms & Privacy Checkbox
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  SizedBox(
                                    width: 28,
                                    height: 28,
                                    child: Checkbox(
                                      value: _acceptedTerms,
                                      activeColor: const Color(0xFF0B4DBB),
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
                                          fontSize: 12.2,
                                          height: 1.35,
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
                                const SizedBox(height: 10),
                                Text(
                                  _error!,
                                  style: TextStyle(color: cs.error, fontSize: 12.5, fontWeight: FontWeight.w600),
                                  textAlign: TextAlign.center,
                                ),
                              ],

                              const SizedBox(height: 14),

                              // Primary Gradient Submit Button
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
                                      blurRadius: 14,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: ElevatedButton(
                                  onPressed: _loading ? null : _submit,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.transparent,
                                    shadowColor: Colors.transparent,
                                    foregroundColor: Colors.white,
                                    minimumSize: const Size.fromHeight(50),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                  ),
                                  child: _loading
                                      ? const SizedBox(
                                          height: 22,
                                          width: 22,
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
                                                style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            const Icon(Icons.arrow_forward_rounded, size: 19),
                                          ],
                                        ),
                                ),
                              ),

                              const SizedBox(height: 14),

                              Row(
                                children: [
                                  Expanded(
                                    child: Divider(
                                      color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 12),
                                    child: Text(
                                      'Yoki',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: isDark ? Colors.white54 : const Color(0xFF64748B),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Divider(
                                      color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 12),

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
                                  minimumSize: const Size.fromHeight(48),
                                  side: BorderSide(
                                    color: isDark ? Colors.white12 : const Color(0xFFDCE5F2),
                                  ),
                                  backgroundColor: isDark ? const Color(0xFF1E2532) : const Color(0xFFF8FAFC),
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
                                          fontSize: 12.5,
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
                                        fontSize: 13,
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
                      ),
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
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 11),
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(
                  colors: [Color(0xFF1D63DC), Color(0xFF0B4DBB)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          color: selected ? null : (isDark ? const Color(0xFF1E2532) : const Color(0xFFF8FAFC)),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? const Color(0xFF0B4DBB)
                : (isDark ? Colors.white12 : const Color(0xFFDCE5F2)),
            width: selected ? 1.5 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: const Color(0xFF0B4DBB).withValues(alpha: 0.25),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: selected
                    ? Colors.white.withValues(alpha: 0.2)
                    : (isDark ? Colors.white10 : Colors.white),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                size: 19,
                color: selected ? Colors.white : (isDark ? Colors.white70 : const Color(0xFF334155)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: selected ? Colors.white : (isDark ? Colors.white : const Color(0xFF0F172A)),
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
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
                padding: EdgeInsets.only(left: 4),
                child: Icon(Icons.check_circle, color: Colors.white, size: 17),
              ),
          ],
        ),
      ),
    );
  }
}

class _PasswordStrengthBar extends StatelessWidget {
  const _PasswordStrengthBar({required this.score});

  final int score;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (score) {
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
              final active = idx < score;
              return Expanded(
                child: Container(
                  height: 4,
                  margin: EdgeInsets.only(right: idx < 3 ? 5 : 0),
                  decoration: BoxDecoration(
                    color: active ? color : const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(width: 10),
        Icon(
          score >= 3 ? Icons.verified_user_outlined : Icons.shield_outlined,
          size: 14,
          color: color,
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: color),
        ),
      ],
    );
  }
}

class _StyledRegionDistrictPicker extends ConsumerWidget {
  const _StyledRegionDistrictPicker({
    required this.regionId,
    required this.districtId,
    required this.decorationBuilder,
    required this.onChanged,
  });

  final int? regionId;
  final int? districtId;
  final InputDecoration Function(String label, IconData icon) decorationBuilder;
  final void Function(int? regionId, int? districtId) onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final regionsAsync = ref.watch(regionsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        regionsAsync.when(
          data: (regions) => DropdownButtonFormField<int>(
            value: regionId,
            isExpanded: true,
            decoration: decorationBuilder(context.l10n.regionFieldLabel, PhosphorIconsRegular.mapPin),
            items: regions
                .map((r) => DropdownMenuItem(value: r.id, child: Text(r.name, overflow: TextOverflow.ellipsis)))
                .toList(),
            onChanged: (value) => onChanged(value, null),
          ),
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => Text(context.l10n.regionsLoadError(e.toString())),
        ),
        if (regionId != null) ...[
          const SizedBox(height: 12),
          Consumer(
            builder: (context, ref, _) {
              final districtsAsync = ref.watch(districtsProvider(regionId!));
              return districtsAsync.when(
                data: (districts) => DropdownButtonFormField<int>(
                  value: districts.any((d) => d.id == districtId) ? districtId : null,
                  isExpanded: true,
                  decoration: decorationBuilder(context.l10n.districtFieldLabel, PhosphorIconsRegular.buildings),
                  items: districts
                      .map((d) => DropdownMenuItem(value: d.id, child: Text(d.name, overflow: TextOverflow.ellipsis)))
                      .toList(),
                  onChanged: (value) => onChanged(regionId, value),
                ),
                loading: () => const LinearProgressIndicator(),
                error: (e, _) => Text(context.l10n.districtsLoadError(e.toString())),
              );
            },
          ),
        ],
      ],
    );
  }
}
