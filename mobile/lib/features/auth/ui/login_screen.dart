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

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _submitting = false;
  String? _serverError;

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _serverError = null);
    if (!_formKey.currentState!.validate()) return;

    final normalizedPhone = PhoneHelper.normalizeOrNull(_phoneController.text)!;
    setState(() => _submitting = true);
    try {
      await ref.read(authProvider.notifier).login(
            phone: normalizedPhone,
            password: _passwordController.text,
          );
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _serverError = e.detail);
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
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

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showLights) ...[
                  StringLightsBar(reduceMotion: reduceMotion),
                  const SizedBox(height: 6),
                ] else
                  const SizedBox(height: 16),
                Row(
                  children: [
                    showSantaHat
                        ? const SantaHatLogo(size: 52, radius: 14)
                        : const RiderKhataLogo(size: 52, radius: 14),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppStrings.appName,
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          if (activeEvent != null)
                            Text(
                              activeEvent.greetingTitle,
                              style: TextStyle(
                                fontFamily: activeEvent.displayFontFamily,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (!kReleaseMode)
                      IconButton(
                        tooltip: 'Server URL',
                        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                        onPressed: () => showServerUrlDialog(context, ref),
                        icon: const Icon(Icons.dns_outlined),
                      ),
                  ],
                ),
                const SizedBox(height: 24),
                Text(
                  AppStrings.loginTitle,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  AppStrings.loginSubtitle,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 24),
                if (visibleError != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.primaryRed.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(12),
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
                  const SizedBox(height: 16),
                ],
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.telephoneNumber],
                  decoration: const InputDecoration(
                    labelText: AppStrings.phoneLabel,
                    hintText: AppStrings.phoneHint,
                    prefixText: '+91 ',
                    prefixIcon: Icon(Icons.phone_outlined),
                  ),
                  validator: (val) {
                    if (val == null || PhoneHelper.normalizeOrNull(val) == null) {
                      return AppStrings.errPhoneInvalid;
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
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
                      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                      onPressed: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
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
                const SizedBox(height: 22),
                FilledButton(
                  onPressed: _submitting ? null : _submit,
                  child: _submitting
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        )
                      : const Text(AppStrings.loginButton),
                ),
                const SizedBox(height: 16),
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
                const SizedBox(height: 8),
                Text(
                  AppStrings.forgotPasswordNote,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                Text(
                  '${AppStrings.appName} v${AppEnv.appVersion}',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
