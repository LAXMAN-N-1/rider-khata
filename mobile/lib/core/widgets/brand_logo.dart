import 'package:flutter/material.dart';

/// Rounded creative Rider Khata emblem shared across Splash and Login.
class RiderKhataLogo extends StatelessWidget {
  final double size;
  final double radius;

  const RiderKhataLogo({
    super.key,
    this.size = 48,
    this.radius = 14,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFF46860).withValues(alpha: 0.25),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Image.asset(
          'assets/branding/rider_khata_logo.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Container(
            width: size,
            height: size,
            color: const Color(0xFFF46860),
            alignment: Alignment.center,
            child: Icon(
              Icons.two_wheeler_outlined,
              color: Colors.white,
              size: size * 0.56,
            ),
          ),
        ),
      ),
    );
  }
}
