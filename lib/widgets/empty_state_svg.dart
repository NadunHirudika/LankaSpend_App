import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class EmptyStateSvg extends StatelessWidget {
  final String title;
  final String subtitle;
  final String svgAsset;
  final Widget? action;

  const EmptyStateSvg({
    super.key,
    required this.title,
    required this.subtitle,
    this.svgAsset = _walletSvg,
    this.action,
  });

  static const String _walletSvg = '''
<svg viewBox="0 0 180 140" fill="none" xmlns="http://www.w3.org/2000/svg">
  <circle cx="90" cy="70" r="56" fill="#6366F1" fill-opacity="0.12"/>
  <rect x="34" y="42" width="112" height="72" rx="18" fill="#1E293B" stroke="#6366F1" stroke-width="2.5"/>
  <rect x="46" y="30" width="88" height="22" rx="8" fill="#10B981" fill-opacity="0.85"/>
  <rect x="106" y="68" width="46" height="22" rx="11" fill="#6366F1"/>
  <circle cx="118" cy="79" r="5" fill="#F8FAFC"/>
  <circle cx="48" cy="26" r="6" fill="#F43F5E"/>
  <circle cx="148" cy="36" r="4" fill="#10B981"/>
  <path d="M54 90H86" stroke="#94A3B8" stroke-width="4" stroke-linecap="round"/>
</svg>
''';

  static const String analyticsSvg = '''
<svg viewBox="0 0 180 140" fill="none" xmlns="http://www.w3.org/2000/svg">
  <circle cx="90" cy="70" r="56" fill="#10B981" fill-opacity="0.12"/>
  <rect x="42" y="76" width="22" height="38" rx="8" fill="#6366F1"/>
  <rect x="79" y="50" width="22" height="64" rx="8" fill="#10B981"/>
  <rect x="116" y="64" width="22" height="50" rx="8" fill="#F43F5E"/>
  <path d="M40 54L74 34L108 46L142 24" stroke="#F8FAFC" stroke-width="3.5" stroke-linecap="round" stroke-linejoin="round"/>
  <circle cx="74" cy="34" r="5" fill="#10B981"/>
  <circle cx="142" cy="24" r="5" fill="#6366F1"/>
</svg>
''';

  static const String brandLogoSvg = '''
<svg viewBox="0 0 120 120" fill="none" xmlns="http://www.w3.org/2000/svg">
  <rect width="120" height="120" rx="32" fill="#0F172A"/>
  <rect x="20" y="22" width="80" height="76" rx="22" fill="#10B981"/>
  <path d="M38 38H52V74H80V86H38V38Z" fill="#6366F1"/>
  <path d="M34 32H48V68H76V80H34V32Z" fill="#F8FAFC"/>
  <circle cx="78" cy="40" r="9" fill="#F43F5E"/>
</svg>
''';

  static const String smsShieldSvg = '''
<svg viewBox="0 0 180 140" fill="none" xmlns="http://www.w3.org/2000/svg">
  <circle cx="90" cy="70" r="56" fill="#6366F1" fill-opacity="0.14"/>
  <rect x="44" y="34" width="92" height="62" rx="16" fill="#1E293B" stroke="#10B981" stroke-width="2.5"/>
  <path d="M58 58H106" stroke="#F8FAFC" stroke-width="4" stroke-linecap="round"/>
  <path d="M58 72H90" stroke="#94A3B8" stroke-width="4" stroke-linecap="round"/>
  <circle cx="128" cy="88" r="22" fill="#10B981"/>
  <path d="M119 88L125.5 94.5L138 82" stroke="#FFFFFF" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>
</svg>
''';

  static const String goalTrophySvg = '''
<svg viewBox="0 0 180 140" fill="none" xmlns="http://www.w3.org/2000/svg">
  <circle cx="90" cy="70" r="56" fill="#F59E0B" fill-opacity="0.13"/>
  <path d="M62 34H118V66C118 81.464 105.464 94 90 94C74.536 94 62 81.464 62 66V34Z" fill="#F59E0B"/>
  <rect x="82" y="92" width="16" height="16" rx="4" fill="#D97706"/>
  <rect x="64" y="106" width="52" height="10" rx="5" fill="#6366F1"/>
  <circle cx="136" cy="40" r="6" fill="#10B981"/>
  <circle cx="44" cy="46" r="5" fill="#F43F5E"/>
</svg>
''';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SvgPicture.string(svgAsset, width: 150, height: 116),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.62),
              ),
            ),
            if (action != null) ...[
              const SizedBox(height: 18),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}
