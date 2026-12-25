import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../../core/services/biometric_service.dart';
import '../../core/theme/app_colors.dart';
import '../../providers/app_state_provider.dart';
import '../../widgets/empty_state_svg.dart';

class AppLockScreen extends StatefulWidget {
  const AppLockScreen({super.key});

  @override
  State<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends State<AppLockScreen> {
  final _pinCtrl = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.read<AppStateProvider>().biometricEnabled) {
        _tryBiometric();
      }
    });
  }

  @override
  void dispose() {
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _tryBiometric() async {
    final ok = await BiometricService.instance.authenticate();
    if (ok && mounted) {
      context.read<AppStateProvider>().unlock();
    }
  }

  void _verifyPin() {
    final ok = context.read<AppStateProvider>().verifyPin(_pinCtrl.text.trim());
    if (!ok) {
      setState(() => _error = 'Incorrect PIN. Please try again.');
      _pinCtrl.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppStateProvider>();
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SvgPicture.string(
                  EmptyStateSvg.brandLogoSvg,
                  width: 82,
                  height: 82,
                ),
                const SizedBox(height: 18),
                Text(
                  'LankaSpend Locked',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Authenticate to access your private financial vault.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: 0.6),
                      ),
                ),
                const SizedBox(height: 24),
                if (appState.hasPin) ...[
                  TextField(
                    controller: _pinCtrl,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    decoration: InputDecoration(
                      labelText: 'Enter PIN',
                      errorText: _error,
                    ),
                    onSubmitted: (_) => _verifyPin(),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _verifyPin,
                      child: const Text('Unlock with PIN'),
                    ),
                  ),
                ],
                if (appState.biometricEnabled) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _tryBiometric,
                    icon: const Icon(
                      Icons.fingerprint_rounded,
                      color: AppColors.indigo,
                    ),
                    label: const Text('Unlock with Biometrics'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
