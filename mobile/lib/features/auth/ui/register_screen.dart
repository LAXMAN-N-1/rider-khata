import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:rider_khata/core/api/api_client.dart';
import 'package:rider_khata/core/formatters.dart';
import 'package:rider_khata/core/strings.dart';
import 'package:rider_khata/design/design.dart';
import 'package:rider_khata/features/auth/providers/auth_provider.dart';
import 'package:rider_khata/features/auth/ui/auth_animations.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _zomatoIdController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final _shakeController = AuthShakeController();

  bool _obscurePassword = true;
  bool _submitting = false;
  bool _succeeded = false;
  String? _serverError;

  @override
  void initState() {
    super.initState();
    _nameController.addListener(_refreshProgress);
    _phoneController.addListener(_refreshProgress);
    _zomatoIdController.addListener(_refreshProgress);
    _passwordController.addListener(_refreshProgress);
    _confirmController.addListener(_refreshProgress);
  }

  void _refreshProgress() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _nameController.removeListener(_refreshProgress);
    _phoneController.removeListener(_refreshProgress);
    _zomatoIdController.removeListener(_refreshProgress);
    _passwordController.removeListener(_refreshProgress);
    _confirmController.removeListener(_refreshProgress);
    _nameController.dispose();
    _phoneController.dispose();
    _zomatoIdController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    _shakeController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _serverError = null);
    if (!_formKey.currentState!.validate()) {
      _shakeController.shake();
      return;
    }

    final normalizedPhone = PhoneHelper.normalizeOrNull(_phoneController.text)!;
    setState(() => _submitting = true);
    try {
      await ref.read(authProvider.notifier).register(
            name: _nameController.text.trim(),
            phone: normalizedPhone,
            zomatoId: _zomatoIdController.text.trim(),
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

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final cs = Theme.of(context).colorScheme;

    final nameDone = _nameController.text.trim().isNotEmpty;
    final phoneDone = PhoneHelper.normalizeOrNull(_phoneController.text) != null;
    final zomatoDone = _zomatoIdController.text.trim().isNotEmpty;
    final passMatch = _passwordController.text.length >= 6 &&
        _confirmController.text == _passwordController.text;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _submitting ? null : () => context.go('/login'),
                    icon: const Icon(Icons.arrow_back_rounded, size: 18),
                    label: const Text(AppStrings.loginLink),
                  ),
                ),
                const SizedBox(height: 4),
                AuthStaggerSlide(
                  index: 0,
                  reduceMotion: reduceMotion,
                  child: Center(
                    child: AnimatedHeroEmblem(
                      icon: Icons.badge_rounded,
                      size: 70,
                      radius: 21,
                      reduceMotion: reduceMotion,
                        gradientColors: [
                          context.rkColors.heroStart,
                          context.rkColors.heroEnd,
                        ],
                        glowColor: context.rkColors.heroStart,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                AuthStaggerSlide(
                  index: 1,
                  reduceMotion: reduceMotion,
                  child: Column(
                    children: [
                      Text(
                        AppStrings.registerTitle,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        AppStrings.registerSubtitle,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: cs.onSurface.withValues(alpha: 0.72),
                            ),
                      ),
                      const SizedBox(height: 14),
                      AnimatedStepProgress(
                        stepsCompleted: [nameDone, phoneDone, zomatoDone, passMatch],
                        reduceMotion: reduceMotion,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                if (_serverError != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: context.rkColors.badgeBackground(context.rkColors.destructive),
                      borderRadius: context.rkRadii.smRadius,
                      border: Border.all(color: context.rkColors.destructive),
                    ),
                    child: Row(
                      children: [
                        Icon(AppIcons.alert, color: context.rkColors.destructive),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _serverError!,
                            style: TextStyle(
                              color: context.rkColors.destructive,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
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
                          controller: _nameController,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: AppStrings.nameLabel,
                            hintText: AppStrings.nameHint,
                            prefixIcon: Icon(Icons.person_outline),
                          ),
                          validator: (val) {
                            if (val == null || val.trim().isEmpty) {
                              return AppStrings.errNameRequired;
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(height: 14),
                      AuthStaggerSlide(
                        index: 3,
                        reduceMotion: reduceMotion,
                        child: TextFormField(
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(10),
                          ],
                          textInputAction: TextInputAction.next,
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
                      ),
                      const SizedBox(height: 14),
                      AuthStaggerSlide(
                        index: 4,
                        reduceMotion: reduceMotion,
                        child: TextFormField(
                          controller: _zomatoIdController,
                          textCapitalization: TextCapitalization.characters,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: AppStrings.zomatoIdLabel,
                            hintText: AppStrings.zomatoIdHint,
                            prefixIcon: Icon(Icons.badge_outlined),
                          ),
                          validator: (val) {
                            if (val == null || val.trim().isEmpty) {
                              return AppStrings.errZomatoIdRequired;
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(height: 14),
                      AuthStaggerSlide(
                        index: 5,
                        reduceMotion: reduceMotion,
                        child: TextFormField(
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          textInputAction: TextInputAction.next,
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
                      ),
                      const SizedBox(height: 14),
                      AuthStaggerSlide(
                        index: 6,
                        reduceMotion: reduceMotion,
                        child: TextFormField(
                          controller: _confirmController,
                          obscureText: _obscurePassword,
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _submitting ? null : _submit(),
                          decoration: InputDecoration(
                            labelText: AppStrings.confirmPasswordLabel,
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: AnimatedSwitcher(
                              duration: reduceMotion
                                  ? Duration.zero
                                  : const Duration(milliseconds: 200),
                              child: passMatch
                                  ? Icon(
                                      Icons.check_circle_rounded,
                                      key: const ValueKey('match_ok'),
                                      color: context.rkColors.incomeInk,
                                    )
                                  : const SizedBox.shrink(key: ValueKey('match_none')),
                            ),
                          ),
                          validator: (val) {
                            if (val != _passwordController.text) {
                              return AppStrings.errPasswordMismatch;
                            }
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                AuthStaggerSlide(
                  index: 7,
                  reduceMotion: reduceMotion,
                  child: AnimatedAuthSubmitButton(
                    label: AppStrings.registerButton,
                    submitting: _submitting,
                    succeeded: _succeeded,
                    onPressed: _submit,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text(AppStrings.haveAccountPrompt),
                    TextButton(
                      onPressed: _submitting ? null : () => context.go('/login'),
                      child: const Text(AppStrings.loginLink),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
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
        ),
      ),
    );
  }
}
