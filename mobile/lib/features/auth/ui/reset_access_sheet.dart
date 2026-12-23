import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/design/design.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/auth/ui/auth_animations.dart';

/// Opens the reel-inspired Admin Reset & 6-box Verification sheet.
Future<void> showResetAccessSheet(
  BuildContext context, {
  String initialPhone = '',
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => ResetAccessSheet(initialPhone: initialPhone),
  );
}

class ResetAccessSheet extends ConsumerStatefulWidget {
  final String initialPhone;

  const ResetAccessSheet({
    super.key,
    this.initialPhone = '',
  });

  @override
  ConsumerState<ResetAccessSheet> createState() => _ResetAccessSheetState();
}

class _ResetAccessSheetState extends ConsumerState<ResetAccessSheet> {
  late final TextEditingController _phoneCtrl;
  final TextEditingController _codeCtrl = TextEditingController();
  final FocusNode _codeFocus = FocusNode();
  final AuthShakeController _shakeCtrl = AuthShakeController();

  bool _onCodeStep = false;
  bool _obscureCode = false;
  bool _submitting = false;
  bool _succeeded = false;
  String? _errorText;
  String? _infoText;
  int _cooldownSeconds = 0;
  Timer? _cooldownTimer;

  @override
  void initState() {
    super.initState();
    final digits = PhoneHelper.normalizeOrNull(widget.initialPhone) ?? '';
    _phoneCtrl = TextEditingController(text: digits);
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _phoneCtrl.dispose();
    _codeCtrl.dispose();
    _codeFocus.dispose();
    _shakeCtrl.dispose();
    super.dispose();
  }

  void _startCooldown([int seconds = 28]) {
    _cooldownTimer?.cancel();
    setState(() => _cooldownSeconds = seconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_cooldownSeconds <= 1) {
        timer.cancel();
        setState(() => _cooldownSeconds = 0);
      } else {
        setState(() => _cooldownSeconds--);
      }
    });
  }

  Future<void> _prepareResetRequest({bool copyMessage = true}) async {
    final normalized = PhoneHelper.normalizeOrNull(_phoneCtrl.text);
    if (normalized == null) {
      setState(() => _errorText = AppStrings.errPhoneInvalid);
      _shakeCtrl.shake();
      return;
    }

    if (copyMessage) {
      final msg =
          'Hi Admin, please reset my Rider Khata password for +91 $normalized.';
      await Clipboard.setData(ClipboardData(text: msg));
    }

    if (!mounted) return;
    setState(() {
      _errorText = null;
      _infoText = copyMessage ? AppStrings.copiedAdminRequest : null;
      _onCodeStep = true;
    });
    _startCooldown(28);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _codeFocus.requestFocus();
    });
  }

  Future<void> _verifyAndSignIn([String? overrideCode]) async {
    final normalized = PhoneHelper.normalizeOrNull(_phoneCtrl.text);
    final code = (overrideCode ?? _codeCtrl.text).trim();
    if (normalized == null) {
      setState(() {
        _onCodeStep = false;
        _errorText = AppStrings.errPhoneInvalid;
      });
      _shakeCtrl.shake();
      return;
    }
    if (code.length < 6) {
      setState(() => _errorText = 'Enter all 6 characters of your admin reset code');
      _shakeCtrl.shake();
      return;
    }

    setState(() {
      _errorText = null;
      _submitting = true;
    });
    try {
      await ref.read(authProvider.notifier).login(
            phone: normalized,
            password: code,
          );
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _succeeded = true;
      });
      await Future<void>.delayed(const Duration(milliseconds: 220));
      if (mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _errorText = e.detail;
        });
        _shakeCtrl.shake();
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _errorText = AppStrings.errNetwork;
        });
        _shakeCtrl.shake();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final cs = Theme.of(context).colorScheme;
    final phoneDisplay = PhoneHelper.normalizeOrNull(_phoneCtrl.text);

    return Padding(
      padding: EdgeInsets.fromLTRB(22, 4, 22, bottomInset + 24),
      child: SingleChildScrollView(
        child: AuthShakeWrapper(
          controller: _shakeCtrl,
          reduceMotion: reduceMotion,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  TextButton.icon(
                    onPressed: _submitting
                        ? null
                        : () {
                            if (_onCodeStep) {
                              setState(() {
                                _onCodeStep = false;
                                _errorText = null;
                                _infoText = null;
                              });
                            } else {
                              Navigator.of(context).pop();
                            }
                          },
                    icon: const Icon(Icons.arrow_back_rounded, size: 18),
                    label: const Text('Back'),
                  ),
                  const Spacer(),
                  if (_onCodeStep)
                    IconButton(
                      tooltip: _obscureCode ? 'Show code' : 'Hide code',
                      onPressed: () => setState(() => _obscureCode = !_obscureCode),
                      icon: Icon(
                        _obscureCode
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 20,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Center(
                child: AnimatedHeroEmblem(
                  icon: _onCodeStep
                      ? Icons.mark_email_read_rounded
                      : Icons.lock_reset_rounded,
                  gradientColors: [
                    context.rkColors.heroStart,
                    context.rkColors.heroEnd,
                  ],
                  glowColor: context.rkColors.violet,
                  reduceMotion: reduceMotion,
                ),
              ),
              const SizedBox(height: 18),
              AnimatedSwitcher(
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 260),
                switchInCurve: Curves.easeOutCubic,
                child: _onCodeStep
                    ? Column(
                        key: const ValueKey('reset_step_verify'),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            AppStrings.resetAccessTitle,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            phoneDisplay != null
                                ? 'Enter the 6-digit code shared by your admin for +91 $phoneDisplay'
                                : AppStrings.resetAccessSubtitle,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: cs.onSurface.withValues(alpha: 0.72),
                                ),
                          ),
                          const SizedBox(height: 22),
                          AnimatedPinBoxes(
                            controller: _codeCtrl,
                            focusNode: _codeFocus,
                            length: 6,
                            obscureText: _obscureCode,
                            hasError: _errorText != null,
                            enabled: !_submitting,
                            reduceMotion: reduceMotion,
                            onChanged: (_) {
                              if (_errorText != null) {
                                setState(() => _errorText = null);
                              }
                            },
                            onCompleted: (code) {
                              if (!_submitting) _verifyAndSignIn(code);
                            },
                          ),
                          const SizedBox(height: 16),
                          if (_infoText != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Text(
                                _infoText!,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: context.rkColors.incomeInk,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          if (_errorText != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Text(
                                _errorText!,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: context.rkColors.destructive,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          Center(
                            child: _cooldownSeconds > 0
                                ? Text(
                                    'Request again in ${_cooldownSeconds}s',
                                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                          color: cs.onSurface.withValues(alpha: 0.65),
                                          fontFeatures: const [FontFeature.tabularFigures()],
                                        ),
                                  )
                                : TextButton.icon(
                                    onPressed: _submitting
                                        ? null
                                        : () => _prepareResetRequest(copyMessage: true),
                                    icon: const Icon(Icons.copy_rounded, size: 16),
                                    label: const Text(AppStrings.copyAdminRequest),
                                  ),
                          ),
                          const SizedBox(height: 18),
                          AnimatedAuthSubmitButton(
                            label: AppStrings.verifyResetCodeButton,
                            submitting: _submitting,
                            succeeded: _succeeded,
                            onPressed: () => _verifyAndSignIn(),
                          ),
                        ],
                      )
                    : Column(
                        key: const ValueKey('reset_step_phone'),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            AppStrings.resetAccessTitle,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            AppStrings.resetPhoneSubtitle,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: cs.onSurface.withValues(alpha: 0.72),
                                ),
                          ),
                          const SizedBox(height: 20),
                          TextField(
                            controller: _phoneCtrl,
                            keyboardType: TextInputType.phone,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(10),
                            ],
                            decoration: const InputDecoration(
                              labelText: AppStrings.phoneLabel,
                              hintText: AppStrings.phoneHint,
                              prefixText: '+91 ',
                              prefixIcon: Icon(Icons.phone_outlined),
                            ),
                            onChanged: (_) {
                              if (_errorText != null) {
                                setState(() => _errorText = null);
                              }
                            },
                          ),
                          if (_errorText != null) ...[
                            const SizedBox(height: 10),
                            Text(
                              _errorText!,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: context.rkColors.destructive,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          FilledButton.icon(
                            onPressed: () => _prepareResetRequest(copyMessage: true),
                            icon: const Icon(Icons.copy_all_rounded, size: 18),
                            label: const Text(AppStrings.sendResetRequestButton),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: () => _prepareResetRequest(copyMessage: false),
                            child: const Text('I already have a 6-digit code'),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
