import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

const Color kJobFormBlue = Color(0xFF0B4DBB);
const Color kJobFormBgLight = Color(0xFFF4F7FC);

/// Formats integer money input with spaces every 3 digits (`4000000` -> `4 000 000`).
class ThousandsSeparatorInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) {
      return const TextEditingValue(text: '', selection: TextSelection.collapsed(offset: 0));
    }
    final formatted = formatDigitsWithSpaces(digits);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

String formatDigitsWithSpaces(String digits) {
  final buf = StringBuffer();
  for (int i = 0; i < digits.length; i++) {
    final fromRight = digits.length - i;
    buf.write(digits[i]);
    if (fromRight > 1 && fromRight % 3 == 1) {
      buf.write(' ');
    }
  }
  return buf.toString();
}

num? parseFormattedAmount(String text) {
  final cleaned = text.replaceAll(RegExp(r'[\s,]'), '').trim();
  if (cleaned.isEmpty) return null;
  return num.tryParse(cleaned);
}

class JobFormCard extends StatelessWidget {
  const JobFormCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF151B26) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? Colors.white10 : const Color(0xFFE5ECF6),
        ),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.03),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: child,
    );
  }
}

class JobFormSectionHeader extends StatelessWidget {
  const JobFormSectionHeader({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.iconColor = kJobFormBlue,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 20, color: iconColor),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 28),
            child: Text(
              subtitle!,
              style: TextStyle(
                fontSize: 12.5,
                color: isDark ? Colors.white60 : const Color(0xFF64748B),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class JobFormEditPill extends StatelessWidget {
  const JobFormEditPill({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E3A8A).withValues(alpha: 0.35) : const Color(0xFFF0F5FF),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isDark ? const Color(0xFF3B82F6).withValues(alpha: 0.4) : const Color(0xFFD5E2FA),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              PhosphorIconsRegular.pencilSimple,
              size: 13,
              color: isDark ? const Color(0xFF93C5FD) : kJobFormBlue,
            ),
            const SizedBox(width: 4),
            Text(
              'Tahrirlash',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isDark ? const Color(0xFF93C5FD) : kJobFormBlue,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class JobFormStepperHeader extends StatelessWidget {
  const JobFormStepperHeader({
    super.key,
    required this.currentStep,
    required this.isEdit,
    required this.onBack,
    required this.onStepTap,
    required this.onHelpTap,
  });

  final int currentStep; // 0..2
  final bool isEdit;
  final VoidCallback onBack;
  final ValueChanged<int> onStepTap;
  final VoidCallback onHelpTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subtitle = switch (currentStep) {
      0 => "Ish yoki xizmat uchun e'lon joylang",
      1 => "Muddat, to'lov va ish shartlarini belgilang",
      _ => "E'lon ma'lumotlarini tekshirib ko'ring",
    };

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF141820) : Colors.white,
        border: Border(
          bottom: BorderSide(
            color: isDark ? Colors.white10 : const Color(0xFFE7EDF6),
          ),
        ),
      ),
      padding: EdgeInsets.fromLTRB(8, MediaQuery.paddingOf(context).top + 6, 12, 14),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                onPressed: onBack,
                icon: Icon(
                  Icons.arrow_back_rounded,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isEdit ? 'Buyurtmani tahrirlash' : 'Yangi buyurtma',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: isDark ? Colors.white60 : const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: "Yo'riqnoma",
                onPressed: onHelpTap,
                icon: Icon(
                  PhosphorIconsRegular.question,
                  size: 24,
                  color: isDark ? Colors.white70 : const Color(0xFF475569),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              children: [
                _StepNode(
                  number: 1,
                  label: "Ma'lumotlar",
                  active: currentStep == 0,
                  completed: currentStep > 0,
                  onTap: () => onStepTap(0),
                ),
                _StepLine(filled: currentStep > 0, isDark: isDark),
                _StepNode(
                  number: 2,
                  label: 'Shartlar',
                  active: currentStep == 1,
                  completed: currentStep > 1,
                  onTap: currentStep >= 1 ? () => onStepTap(1) : null,
                ),
                _StepLine(filled: currentStep > 1, isDark: isDark),
                _StepNode(
                  number: 3,
                  label: "Ko'rib chiqish",
                  active: currentStep == 2,
                  completed: false,
                  onTap: currentStep == 2 ? () => onStepTap(2) : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StepNode extends StatelessWidget {
  const _StepNode({
    required this.number,
    required this.label,
    required this.active,
    required this.completed,
    this.onTap,
  });

  final int number;
  final String label;
  final bool active;
  final bool completed;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final highlighted = active || completed;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: highlighted
                  ? kJobFormBlue
                  : (isDark ? Colors.white10 : const Color(0xFFE7EDF6)),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: completed
                  ? const Icon(Icons.check_rounded, size: 17, color: Colors.white)
                  : Text(
                      '$number',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: highlighted
                            ? Colors.white
                            : (isDark ? Colors.white60 : const Color(0xFF475569)),
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: highlighted ? FontWeight.w800 : FontWeight.w500,
              color: highlighted
                  ? (isDark ? Colors.white : const Color(0xFF0F172A))
                  : (isDark ? Colors.white54 : const Color(0xFF64748B)),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepLine extends StatelessWidget {
  const _StepLine({required this.filled, required this.isDark});

  final bool filled;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 18, left: 6, right: 6),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 2,
          decoration: BoxDecoration(
            color: filled
                ? kJobFormBlue
                : (isDark ? Colors.white12 : const Color(0xFFDEE6F2)),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }
}

InputDecoration jobFieldDecoration(
  BuildContext context, {
  required String hintText,
  IconData? prefixIcon,
  Widget? suffixIcon,
  String? suffixText,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return InputDecoration(
    hintText: hintText,
    hintStyle: TextStyle(
      fontSize: 13.5,
      color: isDark ? Colors.white38 : const Color(0xFF94A3B8),
    ),
    prefixIcon: prefixIcon == null
        ? null
        : Icon(
            prefixIcon,
            size: 19,
            color: isDark ? Colors.white60 : const Color(0xFF475569),
          ),
    suffixIcon: suffixIcon,
    suffixText: suffixText,
    filled: true,
    fillColor: isDark ? const Color(0xFF1C2331) : const Color(0xFFF6F8FC),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(13),
      borderSide: BorderSide(color: isDark ? Colors.white12 : const Color(0xFFE3EAF4)),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(13),
      borderSide: BorderSide(color: isDark ? Colors.white12 : const Color(0xFFE3EAF4)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(13),
      borderSide: const BorderSide(color: kJobFormBlue, width: 1.5),
    ),
  );
}

class JobFieldLabel extends StatelessWidget {
  const JobFieldLabel(this.text, {super.key, this.requiredField = false});

  final String text;
  final bool requiredField;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: RichText(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: isDark ? Colors.white70 : const Color(0xFF1E293B),
          ),
          children: requiredField
              ? const [
                  TextSpan(
                    text: ' *',
                    style: TextStyle(color: Color(0xFFEF4444), fontWeight: FontWeight.w800),
                  ),
                ]
              : const [],
        ),
      ),
    );
  }
}
