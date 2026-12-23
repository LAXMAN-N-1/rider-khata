import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:rider_khata/core/theme.dart';

/// Signature floating gradient emblem with an animated glossy orbital dot,
/// inspired by clean Flutter verification / auth UI animations.
class AnimatedHeroEmblem extends StatefulWidget {
  final IconData? icon;
  final Widget? child;
  final List<Color>? gradientColors;
  final Color? glowColor;
  final double size;
  final double radius;
  final bool reduceMotion;
  final bool showOrbitalDot;
  final VoidCallback? onTap;

  const AnimatedHeroEmblem({
    super.key,
    this.icon,
    this.child,
    this.gradientColors,
    this.glowColor,
    this.size = 72,
    this.radius = 22,
    this.reduceMotion = false,
    this.showOrbitalDot = true,
    this.onTap,
  });

  @override
  State<AnimatedHeroEmblem> createState() => _AnimatedHeroEmblemState();
}

class _AnimatedHeroEmblemState extends State<AnimatedHeroEmblem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
    );
    if (!widget.reduceMotion) {
      _controller.forward();
    } else {
      _controller.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(covariant AnimatedHeroEmblem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.icon != widget.icon ||
        oldWidget.child?.key != widget.child?.key ||
        oldWidget.showOrbitalDot != widget.showOrbitalDot) {
      if (!widget.reduceMotion) {
        _controller.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _replay() {
    if (widget.reduceMotion) return;
    _controller.forward(from: 0.0);
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final colors = widget.gradientColors ??
        [
          cs.primary,
          Color.lerp(cs.primary, const Color(0xFF5B6BFF), 0.55)!,
        ];
    final glow = widget.glowColor ?? colors.last;

    return GestureDetector(
      onTap: widget.onTap != null || !widget.reduceMotion ? _replay : null,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, inner) {
          final t = widget.reduceMotion ? 1.0 : _controller.value;
          final pop = widget.reduceMotion
              ? 1.0
              : Curves.easeOutBack.transform(t.clamp(0.0, 1.0));
          final floatY = widget.reduceMotion
              ? 0.0
              : -math.sin(t * math.pi * 2) * 4.0 * (1.0 - t);
          final orbAngle = widget.reduceMotion ? 0.85 : (t * math.pi * 1.35);

          return Transform.translate(
            offset: Offset(0, floatY),
            child: Transform.scale(
              scale: 0.82 + 0.18 * pop,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Container(
                    width: widget.size + 18,
                    height: widget.size + 18,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(widget.radius + 8),
                      gradient: RadialGradient(
                        colors: [
                          glow.withValues(alpha: 0.24 * t),
                          glow.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                  Container(
                    width: widget.size,
                    height: widget.size,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(widget.radius),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: colors,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: glow.withValues(alpha: 0.30),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: inner,
                  ),
                  if (widget.showOrbitalDot)
                    Positioned(
                      top: widget.size * 0.20 + math.sin(orbAngle) * 5,
                      right: widget.size * 0.16 + math.cos(orbAngle) * 4,
                      child: Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Colors.white, Color(0xFFDDE8FF)],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.18),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
        child: widget.child ??
            Icon(
              widget.icon ?? Icons.verified_user_rounded,
              color: Colors.white,
              size: widget.size * 0.46,
            ),
      ),
    );
  }
}

/// Staggered slide-up + fade entrance for smooth auth choreography.
class AuthStaggerSlide extends StatefulWidget {
  final int index;
  final bool reduceMotion;
  final Widget child;

  const AuthStaggerSlide({
    super.key,
    required this.index,
    required this.reduceMotion,
    required this.child,
  });

  @override
  State<AuthStaggerSlide> createState() => _AuthStaggerSlideState();
}

class _AuthStaggerSlideState extends State<AuthStaggerSlide>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    final start = (widget.index * 0.08).clamp(0.0, 0.45);
    final end = (start + 0.55).clamp(0.2, 1.0);
    final curve = CurvedAnimation(
      parent: _controller,
      curve: Interval(start, end, curve: Curves.easeOutCubic),
    );
    _fade = curve;
    _slide = curve.drive(
      Tween<Offset>(begin: const Offset(0, 0.14), end: Offset.zero),
    );

    if (widget.reduceMotion) {
      _controller.value = 1.0;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.reduceMotion) return widget.child;
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

/// Controller for damped spring horizontal shake on invalid credentials or form errors.
class AuthShakeController extends ChangeNotifier {
  int _nonce = 0;
  int get nonce => _nonce;

  void shake() {
    _nonce++;
    notifyListeners();
  }
}

class AuthShakeWrapper extends StatefulWidget {
  final AuthShakeController controller;
  final bool reduceMotion;
  final Widget child;

  const AuthShakeWrapper({
    super.key,
    required this.controller,
    required this.reduceMotion,
    required this.child,
  });

  @override
  State<AuthShakeWrapper> createState() => _AuthShakeWrapperState();
}

class _AuthShakeWrapperState extends State<AuthShakeWrapper>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    widget.controller.addListener(_onShake);
  }

  @override
  void didUpdateWidget(covariant AuthShakeWrapper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onShake);
      widget.controller.addListener(_onShake);
    }
  }

  void _onShake() {
    if (!mounted || widget.reduceMotion) return;
    _anim.forward(from: 0.0);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onShake);
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.reduceMotion) return widget.child;
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, child) {
        final t = _anim.value;
        final dx = t == 0.0 || t == 1.0
            ? 0.0
            : math.sin(t * math.pi * 5) * (1.0 - t) * 10.0;
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: widget.child,
    );
  }
}

/// Reel-inspired 6-box animated OTP / PIN input with active border glow,
/// keystroke spring pop, peek toggle, and error highlighting.
class AnimatedPinBoxes extends StatefulWidget {
  final TextEditingController controller;
  final FocusNode? focusNode;
  final int length;
  final bool digitsOnly;
  final bool obscureText;
  final bool hasError;
  final bool enabled;
  final bool reduceMotion;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onCompleted;

  const AnimatedPinBoxes({
    super.key,
    required this.controller,
    this.focusNode,
    this.length = 6,
    this.digitsOnly = false,
    this.obscureText = false,
    this.hasError = false,
    this.enabled = true,
    this.reduceMotion = false,
    this.onChanged,
    this.onCompleted,
  });

  @override
  State<AnimatedPinBoxes> createState() => _AnimatedPinBoxesState();
}

class _AnimatedPinBoxesState extends State<AnimatedPinBoxes>
    with SingleTickerProviderStateMixin {
  FocusNode? _ownedFocus;
  late final AnimationController _cursorPulse;
  String _lastText = '';

  FocusNode get _focusNode => widget.focusNode ?? _ownedFocus!;

  @override
  void initState() {
    super.initState();
    if (widget.focusNode == null) {
      _ownedFocus = FocusNode();
    }
    _cursorPulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _lastText = widget.controller.text;
    _focusNode.addListener(_onFocusOrTextChange);
    widget.controller.addListener(_onFocusOrTextChange);
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusOrTextChange);
    widget.controller.removeListener(_onFocusOrTextChange);
    _ownedFocus?.dispose();
    _cursorPulse.dispose();
    super.dispose();
  }

  void _onFocusOrTextChange() {
    if (!mounted) return;
    final current = widget.controller.text;
    if (current != _lastText) {
      _lastText = current;
      widget.onChanged?.call(current);
      if (current.length == widget.length) {
        widget.onCompleted?.call(current);
      }
    }
    if (_focusNode.hasFocus && !widget.reduceMotion) {
      _cursorPulse.forward(from: 0.0);
    }
    setState(() {});
  }

  void _requestFocus() {
    if (!widget.enabled) return;
    _focusNode.requestFocus();
    if (!widget.reduceMotion) {
      _cursorPulse.forward(from: 0.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final raw = widget.controller.text;
    final chars = raw.length > widget.length ? raw.substring(0, widget.length) : raw;
    final focused = _focusNode.hasFocus;
    final activeIndex = chars.length.clamp(0, widget.length - 1);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _requestFocus,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Keep an accessible invisible TextField aligned behind the boxes so
          // mobile keyboards, paste, autofill, and tester.enterText all work.
          Positioned.fill(
            child: Opacity(
              opacity: 0.0,
              child: TextField(
                controller: widget.controller,
                focusNode: _focusNode,
                enabled: widget.enabled,
                keyboardType:
                    widget.digitsOnly ? TextInputType.number : TextInputType.visiblePassword,
                textInputAction: TextInputAction.done,
                maxLength: widget.length,
                autofillHints: const [AutofillHints.oneTimeCode],
                inputFormatters: [
                  if (widget.digitsOnly) FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(widget.length),
                ],
                decoration: const InputDecoration(
                  counterText: '',
                  border: InputBorder.none,
                ),
                onSubmitted: (value) {
                  if (value.length >= widget.length) {
                    widget.onCompleted?.call(value);
                  }
                },
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(widget.length, (i) {
              final hasChar = i < chars.length;
              final isActive = focused && i == activeIndex && chars.length < widget.length;
              final allFilled = chars.length == widget.length;
              final borderColor = widget.hasError
                  ? AppColors.negativeRed
                  : isActive
                      ? cs.primary
                      : allFilled
                          ? AppColors.successGreen.withValues(alpha: 0.72)
                          : hasChar
                              ? cs.primary.withValues(alpha: 0.55)
                              : Theme.of(context).dividerColor.withValues(alpha: 0.35);

              final fillColor = widget.hasError
                  ? AppColors.negativeRed.withValues(alpha: isDark ? 0.14 : 0.06)
                  : isActive
                      ? cs.primary.withValues(alpha: isDark ? 0.16 : 0.06)
                      : hasChar
                          ? cs.surface
                          : cs.surface.withValues(alpha: isDark ? 0.72 : 0.92);

              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: i == widget.length - 1 ? 0 : 8),
                  child: AnimatedContainer(
                    duration: widget.reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    height: 56,
                    decoration: BoxDecoration(
                      color: fillColor,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: borderColor,
                        width: isActive || widget.hasError ? 2.0 : 1.3,
                      ),
                      boxShadow: isActive
                          ? [
                              BoxShadow(
                                color: cs.primary.withValues(alpha: 0.20),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ]
                          : null,
                    ),
                    alignment: Alignment.center,
                    child: hasChar
                        ? TweenAnimationBuilder<double>(
                            key: ValueKey('pin_${i}_${chars[i]}_${widget.obscureText}'),
                            tween: Tween(
                              begin: widget.reduceMotion ? 1.0 : 0.68,
                              end: 1.0,
                            ),
                            duration: widget.reduceMotion
                                ? Duration.zero
                                : const Duration(milliseconds: 220),
                            curve: Curves.easeOutBack,
                            builder: (context, scale, child) =>
                                Transform.scale(scale: scale, child: child),
                            child: widget.obscureText
                                ? Container(
                                    width: 11,
                                    height: 11,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: cs.onSurface,
                                    ),
                                  )
                                : Text(
                                    chars[i],
                                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                          fontWeight: FontWeight.w800,
                                          fontFeatures: const [FontFeature.tabularFigures()],
                                        ),
                                  ),
                          )
                        : isActive
                            ? AnimatedBuilder(
                                animation: _cursorPulse,
                                builder: (context, _) {
                                  final alpha = widget.reduceMotion
                                      ? 0.9
                                      : 0.45 + 0.55 * (0.5 + 0.5 * math.cos(_cursorPulse.value * math.pi * 4));
                                  return Container(
                                    width: 2.4,
                                    height: 22,
                                    decoration: BoxDecoration(
                                      color: cs.primary.withValues(alpha: alpha),
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  );
                                },
                              )
                            : const SizedBox.shrink(),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

/// Segmented step progress bar for Registration with smooth width & color transitions.
class AnimatedStepProgress extends StatelessWidget {
  final List<bool> stepsCompleted;
  final bool reduceMotion;

  const AnimatedStepProgress({
    super.key,
    required this.stepsCompleted,
    this.reduceMotion = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final doneCount = stepsCompleted.where((e) => e).length;
    final allDone = doneCount == stepsCompleted.length;

    return Row(
      children: [
        Expanded(
          child: Row(
            children: List.generate(stepsCompleted.length, (i) {
              final active = stepsCompleted[i];
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: i == stepsCompleted.length - 1 ? 0 : 6),
                  child: AnimatedContainer(
                    duration: reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    height: 6,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(99),
                      color: active
                          ? (allDone ? AppColors.successGreen : cs.primary)
                          : cs.outlineVariant.withValues(alpha: 0.45),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(width: 10),
        AnimatedDefaultTextStyle(
          duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 200),
          style: Theme.of(context).textTheme.labelSmall!.copyWith(
                fontWeight: FontWeight.w700,
                color: allDone ? AppColors.successGreen : cs.primary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
          child: Text('$doneCount/${stepsCompleted.length}'),
        ),
      ],
    );
  }
}

/// FilledButton wrapper with animated spinner / success checkmark transitions.
class AnimatedAuthSubmitButton extends StatelessWidget {
  final String label;
  final bool submitting;
  final bool succeeded;
  final VoidCallback? onPressed;

  const AnimatedAuthSubmitButton({
    super.key,
    required this.label,
    required this.submitting,
    this.succeeded = false,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: submitting || succeeded ? null : onPressed,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        switchInCurve: Curves.easeOutBack,
        switchOutCurve: Curves.easeIn,
        child: succeeded
            ? const Icon(
                Icons.check_rounded,
                key: ValueKey('auth_success'),
                color: Colors.white,
                size: 24,
              )
            : submitting
                ? const SizedBox(
                    key: ValueKey('auth_loading'),
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    label,
                    key: ValueKey('auth_label_$label'),
                  ),
      ),
    );
  }
}
