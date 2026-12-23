#!/usr/bin/env bash
set -euo pipefail

# Enforce that raw Color(0x...) hex literals only live in designated token,
# event-theme, and legacy non-restyled files during the incremental v1.4.0 rollout.
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET_DIR="$ROOT_DIR/mobile/lib"

# Disallow raw hex literals anywhere in design widgets, appearance, widgetbook, and
# migrated v2 modules.
VIOLATIONS=$(grep -rnE "Color\(0x[0-9A-Fa-f]+\)" \
  "$TARGET_DIR/design/widgets" \
  "$TARGET_DIR/design/mascot" \
  "$TARGET_DIR/design/appearance_controller.dart" \
  "$TARGET_DIR/design/appearance_screen.dart" \
  "$TARGET_DIR/widgetbook" \
  "$TARGET_DIR/features/home/ui/app_shell.dart" \
  "$TARGET_DIR/features/home/ui/home_screen.dart" \
  "$TARGET_DIR/features/income/ui/income_screen.dart" \
  "$TARGET_DIR/features/spends/ui/spends_screen.dart" \
  "$TARGET_DIR/features/targets" \
  "$TARGET_DIR/features/profile/ui/profile_screen.dart" \
  "$TARGET_DIR/features/achievements" \
  "$TARGET_DIR/features/orders/ui/add_order_sheet.dart" \
  "$TARGET_DIR/features/entries/ui/add_entry_sheet.dart" \
  "$TARGET_DIR/features/auth/ui/login_screen.dart" \
  "$TARGET_DIR/features/auth/ui/register_screen.dart" \
  "$TARGET_DIR/features/auth/ui/reset_access_sheet.dart" \
  "$TARGET_DIR/features/auth/ui/splash_screen.dart" \
  "$TARGET_DIR/features/auth/ui/rider_launch_scene.dart" \
  "$TARGET_DIR/features/auth/ui/onboarding_screen.dart" 2>/dev/null || true)

if [[ -n "$VIOLATIONS" ]]; then
  echo "ERROR: Raw Color(0x...) hex literal(s) found outside token files:"
  echo "$VIOLATIONS"
  exit 1
fi

echo "Design token hex guard passed."
