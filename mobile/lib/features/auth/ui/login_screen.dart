import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/core/theme.dart';
import 'package:rider_khata/core/widgets/brand_logo.dart';
import 'package:rider_khata/core/widgets/server_url_dialog.dart';
import 'package:rider_khata/events/christmas/festive_widgets.dart';
import 'package:rider_khata/events/event_controller.dart';
import 'package:rider_khata/events/event_theme.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/auth/ui/auth_animations.dart';
import 'package:rider_khata/features/auth/ui/reset_access_sheet.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _pinFocusNode = FocusNode();
  final _shakeController = AuthShakeController();

  bool _obscurePassword = true;
  bool _usePinBoxes = false;
  bool _submitting = false;
  bool _succeeded = false;
  String? _serverError;
  String? _pinError;

  @override
  void initState() {
    super.initState();
    _phoneController.addListener(_onInputChanged);
    _passwordController.addListener(_onInputChanged);
  }

  void _onInputChanged() {
    if (!mounted) return;
    if (_pinError != null && _passwordController.text.length >= 6) {
      setState(() => _pinError = null);
    } else {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _phoneController.removeListener(_onInputChanged);
    _passwordController.removeListener(_onInputChanged);
    _phoneController.dispose();
    _passwordController.dispose();
    _pinFocusNode.dispose();
    _shakeController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _serverError = null;
      _pinError = null;
    });

    final formValid = _formKey.currentState?.validate() ?? false;
    final pinValid = !_usePinBoxes || _passwordController.text.length >= 6;
    if (_usePinBoxes && !pinValid) {
      setState(() => _pinError = AppStrings.errPasswordShort);
    }
    if (!formValid || !pinValid) {
      _shakeController.shake();
      return;
    }

    final normalizedPhone = PhoneHelper.normalizeOrNull(_phoneController.text)!;
    setState(() => _submitting = true);
    try {
      await ref.read(authProvider.notifier).login(
            phone: normalizedPhone,
            password: _passwordController.text,
          );
      if (mounted) {
        setState(() => _succeeded = true);
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _serverError = e.detail);
        _shakeController.shake();
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  void _switchCredentialMode(bool usePin) {
    if (_usePinBoxes == usePin || _submitting) return;
    setState(() {
      _usePinBoxes = usePin;
      _pinError = null;
      if (usePin && _passwordController.text.length > 6) {
        _passwordController.text = _passwordController.text.substring(0, 6);
      }
    });
    if (usePin) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _pinFocusNode.requestFocus();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final sessionError = ref.watch(authProvider).bootstrapError;
    final visibleError = _serverError ?? sessionError;
    final activeEvent = ref.watch(activeEventProvider);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final showLights = activeEvent?.hasEffect(EventEffect.stringLights) == true;
    final showSantaHat = activeEvent?.hasEffect(EventEffect.themedComponents) == true;
    final cs = Theme.of(context).colorScheme;
    final phoneDigits = _phoneController.text.length;
    final phoneReady = PhoneHelper.normalizeOrNull(_phoneController.text) != null;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showLights) ...[
                  StringLightsBar(reduceMotion: reduceMotion),
                  const SizedBox(height: 4),
                ],
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: cs.primary.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.two_wheeler_rounded, size: 15, color: cs.primary),
                          const SizedBox(width: 6),
                          Text(
                            AppStrings.appName,
                            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: cs.primary,
                                ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    if (!kReleaseMode)
                      IconButton(
                        tooltip: 'Server URL',
                        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                        onPressed: () => showServerUrlDialog(context, ref),
                        icon: const Icon(Icons.dns_outlined),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                AuthStaggerSlide(
                  index: 0,
                  reduceMotion: reduceMotion,
                  child: Center(
                    child: AnimatedHeroEmblem(
                      size: 74,
                      radius: 22,
                      reduceMotion: reduceMotion,
                      gradientColors: [
                        cs.primary,
                        Color.lerp(cs.primary, const Color(0xFF6B68FF), 0.45)!,
                      ],
                      glowColor: cs.primary,
                      child: showSantaHat
                          ? const SantaHatLogo(size: 52, radius: 14)
                          : const RiderKhataLogo(size: 52, radius: 14),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                AuthStaggerSlide(
                  index: 1,
                  reduceMotion: reduceMotion,
                  child: Column(
                    children: [
                      if (activeEvent != null) ...[
                        Text(
                          activeEvent.greetingTitle,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: activeEvent.displayFontFamily,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: cs.primary,
                          ),
                        ),
                        const SizedBox(height: 4),
                      ],
                      Text(
                        AppStrings.loginTitle,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        AppStrings.loginSubtitle,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: cs.onSurface.withValues(alpha: 0.72),
                            ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                if (visibleError != null) ...[
                  AuthStaggerSlide(
                    index: 2,
                    reduceMotion: reduceMotion,
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.primaryRed.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.primaryRed),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline, color: AppColors.primaryRed),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              visibleError,
                              style: const TextStyle(
                                color: AppColors.primaryRed,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                AuthShakeWrapper(
                  controller: _shakeController,
                  reduceMotion: reduceMotion,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AuthStaggerSlide(
                        index: 2,
                        reduceMotion: reduceMotion,
                        child: TextFormField(
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(10),
                          ],
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.telephoneNumber],
                          decoration: InputDecoration(
                            labelText: AppStrings.phoneLabel,
                            hintText: AppStrings.phoneHint,
                            prefixText: '+91 ',
                            prefixIcon: const Icon(Icons.phone_outlined),
                            suffixIcon: Padding(
                              padding: const EdgeInsets.only(right: 10),
                              child: Center(
                                widthFactor: 1.0,
                                child: AnimatedContainer(
                                  duration: reduceMotion
                                      ? Duration.zero
                                      : const Duration(milliseconds: 200),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: phoneReady
                                        ? AppColors.successGreen.withValues(alpha: 0.14)
                                        : cs.outlineVariant.withValues(alpha: 0.30),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    phoneReady ? '10/10 ✓' : '$phoneDigits/10',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: phoneReady
                                          ? AppColors.successGreen
                                          : cs.onSurface.withValues(alpha: 0.65),
                                      fontFeatures: const [FontFeature.tabularFigures()],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          validator: (val) {
                            if (val == null || PhoneHelper.normalizeOrNull(val) == null) {
                              return AppStrings.errPhoneInvalid;
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(height: 16),
                      AuthStaggerSlide(
                        index: 3,
                        reduceMotion: reduceMotion,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SizedBox(
                              width: double.infinity,
                              child: Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  Text(
                                    _usePinBoxes
                                        ? AppStrings.pinModeLabel
                                        : AppStrings.passwordModeLabel,
                                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: cs.onSurface.withValues(alpha: 0.75),
                                        ),
                                  ),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _CredentialModeToggle(
                                        usePinBoxes: _usePinBoxes,
                                        reduceMotion: reduceMotion,
                                        onChanged: _switchCredentialMode,
                                      ),
                                      if (_usePinBoxes) ...[
                                        const SizedBox(width: 4),
                                        IconButton(
                                          tooltip: _obscurePassword ? 'Show PIN' : 'Hide PIN',
                                          visualDensity: VisualDensity.compact,
                                          onPressed: () => setState(
                                            () => _obscurePassword = !_obscurePassword,
                                          ),
                                          icon: Icon(
                                            _obscurePassword
                                                ? Icons.visibility_outlined
                                                : Icons.visibility_off_outlined,
                                            size: 20,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            AnimatedSwitcher(
                              duration: reduceMotion
                                  ? Duration.zero
                                  : const Duration(milliseconds: 240),
                              switchInCurve: Curves.easeOutCubic,
                              switchOutCurve: Curves.easeInCubic,
                              child: _usePinBoxes
                                  ? Column(
                                      key: const ValueKey('mode_pin_boxes'),
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        AnimatedPinBoxes(
                                          controller: _passwordController,
                                          focusNode: _pinFocusNode,
                                          length: 6,
                                          obscureText: _obscurePassword,
                                          hasError: _pinError != null || visibleError != null,
                                          enabled: !_submitting,
                                          reduceMotion: reduceMotion,
                                          onCompleted: (pin) {
                                            if (phoneReady && !_submitting) {
                                              _submit();
                                            }
                                          },
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          _pinError ?? AppStrings.pinBoxHint,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: _pinError != null
                                                ? FontWeight.w600
                                                : FontWeight.w500,
                                            color: _pinError != null
                                                ? AppColors.negativeRed
                                                : cs.onSurface.withValues(alpha: 0.65),
                                          ),
                                        ),
                                      ],
                                    )
                                  : TextFormField(
                                      key: const ValueKey('mode_password_field'),
                                      controller: _passwordController,
                                      obscureText: _obscurePassword,
                                      textInputAction: TextInputAction.done,
                                      autofillHints: const [AutofillHints.password],
                                      onFieldSubmitted: (_) => _submitting ? null : _submit(),
                                      decoration: InputDecoration(
                                        labelText: AppStrings.passwordLabel,
                                        hintText: AppStrings.passwordHint,
                                        prefixIcon: const Icon(Icons.lock_outline),
                                        suffixIcon: IconButton(
                                          constraints: const BoxConstraints(
                                            minWidth: 48,
                                            minHeight: 48,
                                          ),
                                          onPressed: () => setState(
                                            () => _obscurePassword = !_obscurePassword,
                                          ),
                                          icon: Icon(
                                            _obscurePassword
                                                ? Icons.visibility_outlined
                                                : Icons.visibility_off_outlined,
                                          ),
                                        ),
                                      ),
                                      validator: (val) {
                                        if (val == null || val.length < 6) {
                                          return AppStrings.errPasswordShort;
                                        }
                                        return null;
                                      },
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                AuthStaggerSlide(
                  index: 4,
                  reduceMotion: reduceMotion,
                  child: AnimatedAuthSubmitButton(
                    label: AppStrings.loginButton,
                    submitting: _submitting,
                    succeeded: _succeeded,
                    onPressed: _submit,
                  ),
                ),
                const SizedBox(height: 14),
                AuthStaggerSlide(
                  index: 5,
                  reduceMotion: reduceMotion,
                  child: Column(
                    children: [
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Text(AppStrings.noAccountPrompt),
                          TextButton(
                            onPressed: _submitting ? null : () => context.go('/register'),
                            child: const Text(AppStrings.createAccountLink),
                          ),
                        ],
                      ),
                      TextButton.icon(
                        onPressed: _submitting
                            ? null
                            : () => showResetAccessSheet(
                                  context,
                                  initialPhone: _phoneController.text,
                                ),
                        icon: const Icon(Icons.key_rounded, size: 17),
                        label: const Text(AppStrings.forgotPasswordAction),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        AppStrings.forgotPasswordNote,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: cs.onSurface.withValues(alpha: 0.65),
                            ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        '${AppStrings.appName} v${AppEnv.appVersion}',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: cs.onSurface.withValues(alpha: 0.55),
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CredentialModeToggle extends StatelessWidget {
  final bool usePinBoxes;
  final bool reduceMotion;
  final ValueChanged<bool> onChanged;

  const _CredentialModeToggle({
    required this.usePinBoxes,
    required this.reduceMotion,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final border = Theme.of(context).dividerColor.withValues(alpha: 0.35);

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ModeChip(
            label: AppStrings.passwordModeLabel,
            selected: !usePinBoxes,
            reduceMotion: reduceMotion,
            onTap: () => onChanged(false),
          ),
          _ModeChip(
            label: AppStrings.pinModeLabel,
            selected: usePinBoxes,
            reduceMotion: reduceMotion,
            onTap: () => onChanged(true),
          ),
        ],
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  final String label;
  final bool selected;
  final bool reduceMotion;
  final VoidCallback onTap;

  const _ModeChip({
    required this.label,
    required this.selected,
    required this.reduceMotion,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? cs.primary.withValues(alpha: 0.14) : Colors.transparent,
          borderRadius: BorderRadius.circular(99),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? cs.primary : cs.onSurface.withValues(alpha: 0.65),
          ),
        ),
      ),
    );
  }
}
