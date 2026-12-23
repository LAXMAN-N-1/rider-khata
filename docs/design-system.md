# Rider Khata — Design System v2 & v1.4.0 Architecture Spec

> **Status:** Phase 1 Checkpoint — **Awaiting User Approval before writing UI code.**  
> **Target Release:** `v1.4.0` (separate from the live `v1.3.x` / Christmas 2026 event series ending 30 Dec 2026 at 23:59:59 IST).

---

## 0. Existing Screens Audit — What We Keep

Before redesigning the visual layer, we audited all existing screens and providers in `mobile/lib/`:

| Area | Existing Files | What We Keep (Battle-Tested Logic & UX) | What Changes in v1.4.0 |
| :--- | :--- | :--- | :--- |
| **Theme & Events Engine** | `core/theme.dart`, `events/event_controller.dart`, `events/event_theme.dart`, `events/event_registry.dart`, `events/christmas/*` | Monotonic server-anchored UTC clock (`effectiveNowUtc`), kill-switch overrides from `/app/config`, automatic expiry at 30 Dec 23:59:59 IST, `ChristmasColors`, `christmas2026Event`, all `christmas/*` painters & `SantaScooterBanner`. | Refactor `lib/design/` tokens (`ThemeExtension`s) as the **Regular** base Style; plug `EventTheme` into the new `Style` selector (`Regular` vs active `Event`) with `Mode` (`System` / `Light` / `Dark`) separated cleanly. |
| **Auth & Launch** | `splash_screen.dart`, `login_screen.dart`, `register_screen.dart`, `reset_access_sheet.dart`, `auth_animations.dart` | 10-digit `+91` normalization, `Password` / `6-Box PIN` toggle, `AnimatedPinBoxes`, `ResetAccessSheet` admin code flow, `RegisterScreen` 4-step progress, `AppEnv.appVersion` footer, debug-only `ServerUrlDialog`. | Replace static `SplashScreen` with layered vector **Rider Ride-In** + time-of-day skies + cold-start retry loop (502/503/504 up to 90s); replace `AppColors.primaryRed` / Material icons with Design System v2 tokens + single icon pack; add 3-slide first-run Onboarding. |
| **Home & Shell** | `app_shell.dart`, `home_screen.dart`, `dashboard_provider.dart` | 5-tab navigation (`Home`, `Earnings`, `Spends`, `Targets`, `Profile`), in-app APK update banner & min-version gate, `Today / Week / Month` x `Profit / Earned` toggles, `Today's Duty` card + tally badge, `Quick Add` chips (max 8, duplicate guard), `Fuel & Mileage` card, notification & low-fuel alerts, `drift` sync badge. | Hero card uses Flame-to-Violet gradient, count-up animated money, integrated 7-day sparkline & animated goal ring; remove redundant/heavy card borders; add calm **Ride Buddy** bike overlay; show max 1 insight at a time; custom morphing bottom bar & branded pull-to-refresh. |
| **Earnings & Orders** | `income_screen.dart`, `add_order_sheet.dart`, `duty_sheets.dart`, `orders_provider.dart`, `income_provider.dart` | `Day / Week / Month` view modes, server-computed `dayMetricsProvider` tally (`Matched`, `Missing`, `Check`), one-tap `Add missing`, `Distance & Dead KM`, `Order Mix`, multi-order toggle (`1 / 2 / 3 Orders`), km sum expression parser (`2.1+1.4 = 3.5`), `Total km only` switch, `Same as last`, `PUT` by `id`. | Custom numeric keypad with dedicated `+` key & optional haptics, spring bottom sheet, swipe-to-edit / swipe-to-delete with Undo on orders list, animated `fl_chart` bars with tap-to-inspect + dimmed future days, shared-axis transitions. |
| **Spends & Fuel** | `spends_screen.dart`, `fuel_screen.dart`, `add_entry_sheet.dart`, `manage_categories_screen.dart`, `vehicle_settings_sheet.dart` | Editable per-user categories (`system_key`, custom color & icon), quick amounts, `Income / Spend / Fuel` entry sheet, full-tank-to-full-tank mileage math, odometer reset & suspicious-segment confirmation, CSV/PDF export triggers. | Tappable `fl_chart` donut segments with animated center total readout, day-grouped spend list with consistent category tokens, swipe actions with Undo, spring drag sheet & animated checkmark close on save. |
| **Targets** | `targets_screen.dart`, `targets_provider.dart` | `Set aside money` flow linked to `income_entry_id`, nearest-deadline sorting, server-calculated `paid`, `remaining`, `daily_needed`, `estimated_finish_date`, completion celebration trigger, Undo on delete. | Calm **Overview strip** (`On track / Tight / Over` + `Adjust deadline` / `Split plan`), collapsed **Road-to-goal** cards with moving bike & 25/50/75/100% milestones, smart post-duty set-aside splitter, **Recurring Monthly EMIs**, pause/archive/priority ordering, contribution edit/delete. |
| **Profile & Reports** | `profile_screen.dart`, `battery_guide_screen.dart`, `export_report_sheet.dart`, `report_pdf_service.dart` | Grouped sections (`Account`, `Report & Export`, `Reminder`, `OEM Battery Guide`, `Danger Zone`), Noto Sans tabular ₹ PDF export, CSV export, `DELETE /me`, `Logout all devices`. | Move theme controls into a dedicated **`Profile > Appearance`** screen (preview cards with circular reveal, animation tier, Ride Buddy controls, haptics, High-Contrast sunlight toggle, synced preferences JSON) + **`Profile > Achievements`** badge grid. |

**Unchanged Core Invariants:**
- Money is `NUMERIC(10,2)` in Postgres, **string** in JSON APIs, and **integer paise** (`int`) in Dart. Never use `double` for currency.
- `client_id` idempotency, soft-delete + restore, `404` isolation on other users' records, `Asia/Kolkata` dates, calendar weeks (`Mon–Sun`), and **one server-side source of truth** for all metrics.
- Existing `Add/Edit` rules stay intact: at most one day entry per `(user_id, entry_date)`, `PUT` replaces values (never adds), orders and day entry are never double-counted.

---

## 1. Craft & Engineering Standards

### Anti-AI-Slop Checklist (Reject Gate)
1. **Single Icon Family:** Bundle **Lucide Icons** (consistent 1.8px rounded stroke icon set) everywhere in `mobile/lib/design/app_icons.dart`, plus custom category glyphs drawn in the exact same stroke weight/corner language. **Zero** emojis (`🛵`, `💰`, `🔥`) in UI chrome and **zero** mixed Material Outlined/Rounded/Filled icons.
2. **Strict Colour Semantics (No Ambiguous Red):**
   - **Violet (`#8B5CF6` Dark / `#6D4AE0` Light):** Focus rings, active segments/chips/tabs, **Today** bar & day highlight, and non-destructive calm primary toggles/completion buttons such as **`End Duty`**.
   - **Flame (`#FF4F5E` / `#E03445` / `#E83A4B`):** ONLY primary affirmative CTAs (`Save`, `Set Aside`, `Login`), the global `+` FAB, and brand/streak identity.
   - **Destructive Crimson (`#F87171` Dark / `#DC2626` Light, Outlined + Icon + Confirm):** Reserved strictly for `Delete`, `Logout`, `Logout all devices`, and `Delete account`. `End Duty` must NEVER look destructive.
   - **Income Emerald (`#1FD18B` / `#0B7D56`) & Spend Rose (`#FF6B8A` / `#C82D51`):** Money flows always pair color with `+`/`-` signs and directional icons.
   - **Errors:** Always combine alert icon + legible text + rose/crimson border.
3. **Restrained Surfaces & Readability:** Gradients are strictly reserved for **3 surfaces**: Hero Money Card, Launch / Splash scene, and Celebration Overlays. Small captions on the Hero gradient must use **100% opaque `#FFFFFF`** or a dark scrim pill (`rgba(11,15,26,0.28)`) so contrast stays >= 4.9:1. Goal rings are enlarged (>= 84dp) with non-cramped labels; Quick Add chips always pair a category icon + category color; streak chips use a flame stroke icon + `3-day streak`.
4. **Reconciled Shared Fixtures (`docs/fixtures/v2_preview_fixture.json`):** Mocks, Widgetbook previews, and golden tests read from one mathematically reconciled dataset (Calendar Week Mon–Sun, Today = Wed 23 Dec highlighted in Violet, Thu–Sun future bars dimmed, payout-only per-order/per-km math with tips shown separately, server-derived target totals & pace dates).
5. **Strict Token Discipline:** Zero hard-coded `Color(0x...)`, magic pixel spacings, font sizes, radii, or durations inside feature widgets. A CI grep/Dart check in `.github/workflows/` will fail builds if raw hex literals appear outside `lib/design/`, `lib/events/`, or `core/categories_helper.dart`.
6. **No Default Material Leftovers:** Custom `ThemeData` overrides splash/highlight/hover/focus ripples, `Switch`, `SegmentedButton`, `FilterChip`/`ChoiceChip`, `Slider`, and `SnackBar` so there are zero default purple ripples or stock Material chips.
7. **Typography & Scaling Integrity:** Bundle `Plus Jakarta Sans` (Regular 400, Medium 500, SemiBold 600, Bold 700, ExtraBold 800, OFL license) with `FontFeature.tabularFigures()` on every amount, km, percentage, and timer. Every screen must pass overflow tests at `TextScaler.linear(1.3)`. Left-align multi-line body copy (no centered paragraphs).
8. **Affordances & Purposeful Motion:** Switches look like switches (`Total km only`), actions look like buttons (`Same as last`), FABs never force cards to shrink width (protected by `96dp` scroll clearance, while Targets tab uses an explicit `Add target` pill FAB), and Ride Buddy appears as a floating curved-path overlay rather than a permanent Home card. Max **3 concurrent animations** on screen; zero blocking animations; `Reduce Motion` and `Minimal` tier render crisp static states.
9. **Rider-to-Rider Voice:** Direct, warm, concise copy in `lib/core/strings.dart` (e.g., *"Doubles pay ₹6 more per order than singles"*, *"Share of trips: 48% single, 44% double, 8% triple"*).

### Package & Analysis Standards
- New design-system directory:
  ```text
  mobile/lib/design/
    design.dart              # Barrel export
    app_colors.dart          # ThemeExtension<AppColors> (Regular Light/Dark + HighContrast + Event overrides)
    app_typography.dart      # ThemeExtension<AppTypography> (Plus Jakarta Sans scale + tabular numerals)
    app_spacing.dart         # ThemeExtension<AppSpacing> (4pt grid tokens + insets)
    app_radii.dart           # ThemeExtension<AppRadii> (12, 16, 24, 28, pill)
    app_motion.dart          # ThemeExtension<AppMotion> (durations + curves + spring helpers)
    app_shadows.dart         # ThemeExtension<AppShadows> (light elevation + dark hairline/tonal depth)
    app_icons.dart           # Typed single-family icon registry (Lucide + matching category glyphs)
    app_theme_builder.dart   # Composes Style x Mode x HighContrast into ThemeData
    widgets/
      rk_button.dart         # Primary, Secondary, Destructive, Ghost (min 48dp, haptic, loading morph)
      rk_card.dart           # Surface card, HeroGradientCard, InteractiveCard
      rk_chip.dart           # Toggle pill & filter chip (no Material purple ripple)
      rk_input.dart          # Currency/km/text fields with tabular formatter & validation slot
      rk_keypad.dart         # In-app rider numeric keypad with dedicated '+' km sum key & haptics
      rk_sheet.dart          # Spring draggable bottom sheet wrapper
      rk_list_tile.dart      # Swipe-to-edit / swipe-to-delete row with Undo & semantic badge
      rk_nav_bar.dart        # Animated 5-tab bottom navigation bar with morphing indicator
      rk_chart_theme.dart    # Shared fl_chart grid, tooltip, axis, and color helpers
      rk_skeleton.dart       # Shimmer skeletons matching real card geometry
      rk_empty_state.dart    # Consistent vector empty/error/retry blocks
      rk_badge.dart          # Semantic status pills (Matched, Missing, Check, Due, Completed)
      rk_animated_number.dart# Smooth count-up currency/metric ticker (respects Reduce Motion)
      rk_circular_reveal.dart# Circular reveal clipper for Profile > Appearance style switches
  ```
- Enable stricter rules in `mobile/analysis_options.yaml` (`prefer_const_constructors`, `prefer_const_declarations`, `avoid_unnecessary_containers`, `sized_box_for_whitespace`, `use_super_parameters`, `unawaited_futures`, `directives_ordering`) + enforce `dart format --output=none --set-exit-if-changed`.
- Keep `build()` methods concise (~80 lines max) by composing small `const` subwidgets.

---

## 2. Design System v2 Tokens & Verified Contrast

### Color Tokens (`AppColors` ThemeExtension)

| Semantic Role | Token Name | Dark (`#0B0F1A` base) | Light (`#F6F7FB` base) | High Contrast Override (Light Sunlight) |
| :--- | :--- | :--- | :--- | :--- |
| App canvas | `bg` | `#0B0F1A` | `#F6F7FB` | `#FFFFFF` |
| Card surface | `surface` | `#121829` | `#FFFFFF` | `#FFFFFF` |
| Raised / Chip fill | `surfaceRaised` | `#1A2238` | `#EEF0F8` | `#E4E8F5` |
| Hairline border | `outline` | `#2A3350` | `#E1E5F2` | `#9CA6C4` |
| Primary text | `textPrimary` | `#F4F6FF` | `#131A33` | `#090D1C` |
| Muted text | `textMuted` | `#9AA5C4` | `#4A5472` | `#323B56` |
| Primary (Flame) | `primary` | `#FF4F5E` | `#E83A4B` | `#C82032` |
| Primary Ink (AA small text / button bg) | `primaryInk` | `#E03445` | `#D62B3E` | `#B51B2C` |
| Secondary (Violet) | `secondary` | `#8B5CF6` | `#6D4AE0` | `#5130C2` |
| Accent (Aqua) | `accent` | `#19D3C5` | `#0AA79B` | `#066E66` |
| Accent Ink (AA small text) | `accentInk` | `#19D3C5` | `#087F76` | `#066E66` |
| Income (Emerald) | `income` | `#1FD18B` | `#0E9F6E` | `#086646` |
| Income Ink (AA small text) | `incomeInk` | `#1FD18B` | `#0B7D56` | `#086646` |
| Spend (Rose) | `spend` | `#FF6B8A` | `#E5486B` | `#B21E42` |
| Spend Ink (AA small text) | `spendInk` | `#FF6B8A` | `#C82D51` | `#B21E42` |
| Warning (Amber) | `warning` | `#FFB22E` | `#B86E00` | `#8C5100` |
| Warning Ink (AA small text) | `warningInk` | `#FFB22E` | `#9A5B00` | `#8C5100` |
| Gold (Achievements) | `gold` | `#FFC857` | `#D99A00` | `#855C00` |
| Gold Ink (AA small text) | `goldInk` | `#FFC857` | `#8F6300` | `#855C00` |

> **Hero Gradient Rule:** Only used on the Home Money Card, Launch / Splash scene, and Achievements celebrations. Stops tuned for white-text >= 4.5:1 AA readability:
> - Light Hero Gradient: `#D62B3E` -> `#6D4AE0` (`4.91:1` to `5.67:1` with `#FFFFFF`)
> - Dark Hero Gradient: `#D93347` -> `#633FD6` (deep luminous Flame -> Violet so white headlines stay crisp above `4.7:1`)

### WCAG 2.1 Contrast Verification Summary

Computed programmatically via WCAG relative luminance:
- **Dark mode (`#F4F6FF` on `#0B0F1A` / `#121829`):** `17.74:1` / `16.39:1`; Muted `#9AA5C4`: `7.20:1`; Flame `#FF4F5E`: `5.50:1`; Aqua `#19D3C5`: `9.40:1`; Income `#1FD18B`: `8.88:1`; Spend `#FF6B8A`: `6.50:1`; Warning `#FFB22E`: `9.81:1`; Gold `#FFC857`: `11.49:1` — **all >= 4.5:1**.
- **Light mode (`#131A33` on `#F6F7FB` / `#FFFFFF`):** `16.04:1` / `17.17:1`; Muted `#4A5472`: `7.54:1` on `#FFFFFF` (`6.55:1` on `#EEF0F8`); Violet `#6D4AE0`: `5.67:1`.
- **Light Ink Tokens (`*Ink` on `#FFFFFF`):** Because bright `#0E9F6E` (`3.39:1`), `#E5486B` (`3.84:1`), `#0AA79B` (`2.99:1`), and `#D99A00` (`2.45:1`) work best as large fills/icons/rings, **all body/caption text on light cards** uses the verified AA `*Ink` tokens: Income `#0B7D56` (**5.14:1**), Spend `#C82D51` (**5.32:1**), Aqua `#087F76` (**4.88:1**), Flame `#D62B3E` (**4.91:1**), Gold `#8F6300` (**>=4.8:1**). And **High Contrast** mode turns pure `#FFFFFF` backgrounds + deeper inks (`6.5:1+`) for midday sunlight outdoors.
- **Non-color cues:** Positive/negative amounts always include `+`/`-` signs and up/down directional icons.

### Typography (`AppTypography` ThemeExtension)
Bundled **Plus Jakarta Sans** (`Regular`, `Medium`, `SemiBold`, `Bold`, `ExtraBold` TTFs in `mobile/assets/fonts/`, OFL). Christmas Event style keeps `MountainsOfChristmas` strictly for festive greeting headings; numbers stay in tabular `Plus Jakarta Sans`.

| Role | Size / Line-Height | Weight | Usage |
| :--- | :--- | :--- | :--- |
| `display` | `34 / 40` (`tabularFigures`) | `w800` | Hero Net Profit / Earnings, Splash wordmark |
| `title` | `22 / 28` | `w700` | AppBar headings, Card hero headers |
| `subtitle` | `17 / 24` | `w600` | Section titles, Duty/Target card names |
| `body` | `15 / 22` | `w500` | Primary list rows, insights, form inputs |
| `label` | `13 / 18` | `w600` | Buttons, chips, badges, tabs |
| `caption` | `12 / 16` (`tabularFigures`) | `w500` | Dates (`Wed 16 Dec`), helper text, timestamps |

### Spacing, Radii, Shadows & Motion (`AppSpacing`, `AppRadii`, `AppShadows`, `AppMotion`)
- **4-point Grid (`AppSpacing`):** `xxs: 4`, `xs: 8`, `sm: 12`, `md: 16`, `lg: 20`, `xl: 24`, `xxl: 32`, `scrollBottomClearance: 96` (prevents FAB overlap).
- **Radii (`AppRadii`):** `sm: 12` (inputs, chips), `md: 16` (standard cards, list tiles), `lg: 24` (hero card, bottom sheets), `xl: 28` (launch modal, celebration cards), `pill: 999` (toggles, badges).
- **Depth (`AppShadows`):** Light mode uses subtle dual-layer shadows (`0 2px 8px rgba(19,26,51,0.04)` + `0 8px 24px rgba(19,26,51,0.06)`). Dark mode uses zero heavy drop shadows and relies on surface tonal step (`#0B0F1A` -> `#121829` -> `#1A2238`) + `1px` `#2A3350` outline. Zero `BackdropFilter` blur in scrollable lists.
- **Motion (`AppMotion`):**
  - Durations: `instant: 90ms`, `quick: 160ms`, `standard: 260ms`, `emphasized: 420ms`, `reveal: 500ms`, `scene: 700ms+`.
  - Curves: `standard = Cubic(0.2, 0, 0, 1)`, `enter = Curves.easeOutCubic`, `exit = Curves.easeInCubic`, `spring = Curves.easeOutBack` / `SpringDescription(mass: 1, stiffness: 380, damping: 28)`.
  - Rules: max 3 concurrent screen animations; every animation interruptible and pauses when `AppLifecycleState != resumed` or battery saver / Reduce Motion / `Minimal` tier is active.

---

## 3. Style (`Regular` vs `Event`) & `Profile > Appearance`

Two orthogonal user choices:
1. **`ThemeStylePreference` (`regular` | `event`):**
   - `Regular` is always available (Design System v2 Flame + Violet + Aqua).
   - `Event` is unlocked **only when an event is active** in `EventController` (`christmas2026Event` today; `newYear2027Event` next). It wraps the existing `EventController` / `EventTheme` engine rather than duplicating it.
   - If the user has never explicitly overridden `style` and an event is active, default to `Event`. When an event expires (e.g., 31 Dec `00:00 IST`), transition smoothly back to `Regular`, show a gentle one-time banner/toast (*"Christmas theme ended — switched back to Regular look"*), and hide the `Event` card until the next event opens. When a new event starts, present a one-time bottom sheet: *"[Event Name] is here — try it?"* (`Try it`, `Not now`).
2. **`ThemeMode` (`system` | `light` | `dark`)** + **`High Contrast` toggle** for bright sunlight.

### `Profile > Appearance` Screen & Server Preferences Sync
- Replaces inline theme rows in Profile with a dedicated **`AppearanceScreen`** (`/appearance`):
  - **Style Preview Cards (2-column large cards):** Mini live UI preview of `Regular` and the active `Event` (showing event name & end date, e.g., *Christmas Special · Until 30 Dec*). If no event is active, show `Regular` selected and a subtle card: *"Next event: coming soon"*.
  - **Circular Reveal Transition:** Switching Style triggers a 500ms `CircularRevealOverlay` expanding outward from the tapped preview card's center coordinates (falls back to clean crossfade when `Reduce Motion` / `Minimal` animations are active).
  - **Mode Segmented Control:** `System` | `Light` | `Dark` + `High contrast (sunlight)` switch.
  - **Motion & Companion Controls:**
    - `Animations`: `Full` | `Balanced` (default) | `Minimal`
    - `Ride buddy`: On / Off + `Frequency`: `Often` | `Sometimes` (default) | `Rarely`
    - `Festive / Celebration sounds`: On / Off (default Off)
    - `Haptic feedback`: On / Off (default On)
- **Persistence & Sync (Additive Backend Migration):**
  - Add nullable/default JSONB column `preferences JSONB NOT NULL DEFAULT '{}'` to `users` (`backend/alembic/versions/0010_...`).
  - Expose `preferences` cleanly in `GET /me` and `PUT /me` (additive, backward-compatible). Cache locally in `SharedPreferences` for zero-delay startup; sync silently to `/me` when online so reinstalling keeps all appearance & buddy choices.

---

## 4. Launch Experience (Rider Ride-In & Cold-Start Resilience)

- **Android 12+ Native Splash:** Match `windowBackground` / `Theme.Launch` background to the app theme background (`#0B0F1A` dark / `#F6F7FB` light) so there is zero white flash.
- **Flutter Launch Scene (`2.4s` full / `1.4s` minimum if already ready / `0.8s` quick resume / tap anywhere to skip):**
  - Rendered through an abstract `MascotRenderer` interface so layered `CustomPainter` vectors today can be swapped cleanly for Rive/Lottie later without touching `SplashScreen`.
  - **Time-of-day sky & ambient lighting** (from local phone clock): `Morning` (`05–11`), `Day` (`11–17`), `Evening` (`17–20`), `Night` (`20–05` with warm headlight cone + glowing city windows).
  - **Layered Ride-In Choreography:**
    1. 3-layer parallax city skyline + moving dashed road stripes.
    2. Original neutral delivery scooter-bike (`Flame` + `Violet` accents, neutral delivery box — **zero competitor brand logos/colors**) rides in from left: spinning spokes, gentle suspension bob, slight lean-in, fluttering scarf, soft exhaust puffs.
    3. Bike brakes gently in center, rider raises a friendly wave, **Rider Khata** wordmark + 1-line tagline fade in, and shared-element hero transition carries the emblem into Home.
- **Cold-Start Resilience (Render / Neon Free Tier):**
  - On `502`, `503`, `504`, or connection timeout during `/app/config` or `/me` bootstrap (and first post-login request), **never show raw stack/HTTP text**.
  - Keep the rider cruising gently along the road with calm caption: *"Waking up the server — this can take up to a minute"* while retrying automatically with capped exponential backoff (`2s -> 4s -> 6s -> 8s -> 10s`) for up to **90 seconds**, before offering a clean `Try Again` button.

---

## 5. Ride Buddy (Animated Screen Rider)

- **Lifecycle & Calm Timing Rules:**
  - Appears on `Home` (and briefly on `Earnings` right after `End duty`) once after initial data load settles, then every **2–3 minutes** of calm idle time (tunable via `Often` / `Sometimes` / `Rarely` in Appearance).
  - **Auto-suppresses** whenever: keyboard is open (`viewInsets.bottom > 0`), any text field has focus, a bottom sheet or dialog is open, list is actively scrolling fast, app is backgrounded, `Animations == Minimal`, Battery Saver is active, or `Reduce motion` is enabled.
- **Path & Geometry:**
  - Smooth `CubicBezier` path entering from screen edge, climbing gently across top/side margins with bike pitch (`atan2(dy, dx)` tangent rotation) and a subtle wheelie tilt on ascent, pausing briefly in a safe margin, waving with an anchored speech bubble (*"Hi Nagamalla, ready to ride?"*), and riding cleanly off-screen. Total trip: `5–7s`.
  - Wrapped in `IgnorePointer` everywhere except the exact bike hitbox so lists/buttons behind it never miss taps. Never enters the bottom `110dp` FAB/nav zone or overlaps active input controls.
- **Interactive Tap & Curated Library:**
  - Tapping the bike gives a subtle haptic chirp (or gentle horn sound only if `Sounds == On`), pops a witty/encouraging line, and cycles **40+ rider-to-rider messages** stored in `AppStrings` across 7 categories (*Morning/Evening greeting, Goal pace, Orders streak, End-duty reminder, Mileage/Fuel care, Milestones, Road safety*), deduplicated across a **10-minute cooldown**, with zero guilt or nagging.
  - **Event Style Skin:** Swaps to the existing Santa delivery scooter skin automatically during Christmas via `MascotRenderer`.

---

## 6. Screen-by-Screen Upgrade Blueprint

1. **Home:** Flame-to-Violet hero card (`Today / Week / Month` x `Profit / Earned`) with animated `RkAnimatedNumber` count-up, inline 7-day sparkline, and animated goal progress ring; consolidated `Today's Duty` card with status pill (`Matched` / `Missing` / `Check`) + `Start duty` or `End duty`; Quick Add chips; Bike & Range summary card; max **1 smart insight card**; branded pull-to-refresh; first-load-only stagger entrance.
2. **Earnings:** Animated growing `fl_chart` bars with tap-to-inspect value callout, highlighted today bar, dimmed future days, smooth `Day / Week / Month` transitions, `Order Mix` (`1x / 2x / 3x`) breakdown, best hours card, and order rows with swipe-to-edit / swipe-to-delete + Undo snackbar.
3. **Spends:** Animated sweeping donut chart where tapping any slice updates the center readout (`Category + ₹ Amount + %`), animated legend rows, and day-grouped transaction list with consistent Lucide + category icon badges and swipe actions.
4. **Add Sheets (`AddOrderSheet`, `AddEntrySheet`, `Fuel`):** Spring-driven draggable bottom sheets, integrated **`RkKeypad`** (optional/custom numeric pad with dedicated `+` key for km sums like `2.1+1.4 = 3.5` and haptic ticks), live calculation strip, and animated draw-in checkmark + haptic pop before closing back into the updated card.
5. **Navigation & Onboarding:** Custom 5-tab `RkNavBar` with sliding Flame/Violet indicator pill and active icon bounce; shared-axis Z/X transitions via `go_router`; 3-slide first-run Onboarding showcasing *Log Orders -> Close Day & Match -> Hit Targets*, followed by a calm notification-permission explainer.
6. **States:** Layout-matched shimmer skeletons, clean vector empty states (one primary CTA), and friendly offline/retry cards.

---

## 7. Server-Evaluated Achievements & Celebrations

- **Backend Table (`achievements`):** `(id, user_id FK CASCADE, key text, tier text, metadata jsonb, earned_at timestamptz, seen_at timestamptz null)`, `UNIQUE(user_id, key)`.
- **Server Rules Evaluated Idempotently on Writes:**
  - `daily_goal_reached`, `daily_goal_20_plus`, `best_day_ever`, `best_week_ever`, `best_month_ever`
  - `best_per_hour`, `best_per_km`, `best_mileage`
  - `streak_3_days`, `streak_7_days`, `streak_14_days`, `streak_30_days`, `tally_matched_streak_5`
  - `orders_100`, `orders_500`, `km_500`, `km_1000`
  - `target_25`, `target_50`, `target_75`, `target_100`, `target_completed`, `loan_emi_cleared`, `first_week_rider`
- **API:** `GET /api/v1/achievements` (all + locked progress), `GET /api/v1/achievements/pending` (unseen), `POST /api/v1/achievements/{id}/seen`.
- **UI Tiers & Fair Pacing:**
  - **Small:** Floating celebration toast + haptic + micro confetti pop.
  - **Medium:** Cheer bottom sheet with mascot & exact stat badge.
  - **Big** (goal done, best day, target completed): Full-screen confetti & Gold badge reveal with **Share Milestone Card** (`RepaintBoundary` -> PNG -> native share sheet, works offline). Capped at **1 Big celebration per day**; extras queue cleanly for later and respect `Celebrations Off` in `Profile > Achievements`.

---

## 8. Targets Overhaul (Calm Planning + Road-to-Goal)

- **Backend Additions (Additive `targets` columns + endpoints):**
  - `priority int default 0`, `paused_at timestamptz null`, `archived_at timestamptz null`, `icon_key text default 'flag'`
  - `recurrence text default 'none'` (`none` | `monthly`), `recurrence_day int null` (1–28/31), `next_due_date date null`
  - `users.preferences` also stores `set_aside_mode` (`percent` | `fixed`) & `set_aside_value`.
  - Endpoints: `PUT /targets/order`, `POST /targets/{id}/pause`, `POST /targets/{id}/resume`, `POST /targets/{id}/mark-paid` (advances recurring monthly EMI to next cycle), `POST /targets/smart-set-aside`, `PUT /targets/{id}/contributions/{cid}`.
- **UI Overhaul:**
  - **Calm Overview Strip:** Total remaining, combined ₹/day needed across active targets, and a plain-word status badge (**`On track`** | **`Tight`** | **`Over`**) with one-tap **`Adjust deadline`** or **`Split the plan`** actions — replacing alarming raw percentage warnings.
  - **Road-to-Goal Cards (Collapsed by Default):** A scenic road progress track showing `25%`, `50%`, `75%`, `100%` milestones with our little rider bike positioned at exact progress, schedule chip (`Ahead`, `On track`, `Behind`), and pace-based `Est. finish`. Expanding reveals paid/remaining, recurring monthly EMI controls (`Mark paid`, 3-day reminder), Pause/Priority actions, and full contribution history with swipe Edit/Delete + Undo.
  - **Post-Duty Smart Set-Aside:** After `End duty`, offer one-tap split across active targets by nearest deadline / priority with `Accept` or `Edit`.

### Custom Keypad (`RkKeypad`) Contract & Accessibility
- **Hardware Keyboard, Paste & Cursor Support:** `RkInput` binds a real `EditableText` / `TextFormField` controller with `TextSelection` tracking so hardware keyboards, clipboard paste (filtered cleanly to `0-9`, `.`, `+` in km mode), and tapping mid-string to edit at an arbitrary cursor offset all work seamlessly alongside the on-screen tap keypad.
- **TalkBack & Semantics:** Every keypad cell exposes explicit `Semantics(button: true, label: ...)` strings (`"Add plus for km sum"`, `"Backspace"`, `"Decimal point"`, `"Move to next field"`, `"Done"`, `"Save entry"`). Minimum key height is `48dp` and scales smoothly up to `1.3x` font size.
- **Deterministic Action Keys:**
  - **`Next`:** Evaluates and commits any open km sum (e.g. `2.1+1.4` -> `3.5`) or shows inline field validation, then advances focus along the form order (`Trip payout -> Tip -> Pickup km -> Drop km` or `Total km`).
  - **`Done` (last field / hardware IME):** Evaluates active expression, collapses keypad to reveal full summary, and submits if valid.
  - **`Save`:** Evaluates all expressions, runs validation (scrolls first error into view on invalid), triggers haptic pulse + checkmark draw animation, saves locally/remotely with `client_id`.

### Widgetbook Component Catalog (`mobile/lib/widgetbook/`)
- Dedicated runnable entrypoint (`flutter run -t lib/widgetbook/main_widgetbook.dart`) so every Design System v2 token, widget state (`RkButton`, `HeroGradientCard`, `AnimatedPinBoxes`, `RkKeypad`, `RoadGoalTrack`, `RkNavBar`, `RkSkeleton`, `MascotRenderer`, `CelebrationOverlay`), and motion preset can be inspected interactively on an actual Android phone across `Regular` / `Christmas Event`, `Light` / `Dark` / `High Contrast`, and `1.0x` / `1.3x` text scaling.

---

## 9. Phase Plan & Verification Gates

| Phase | Scope | Exit Gate |
| :--- | :--- | :--- |
| **1. Design Approval (Updated)** | `docs/design-system.md`, shared fixture `docs/fixtures/v2_preview_fixture.json`, Dark & Light mocks (Home, Earnings, Add Order, Targets) + F extra mocks (Appearance, Spends, Profile, Empty/Loading/Error, Launch storyboard, Ride Buddy overlay, Celebration & Achievements, `1.3x` scale) | Reconciled mocks verified visually + user review |
| **2. Foundations (Next)** | (1) `mobile/lib/design/` tokens (`AppColors`, `AppTypography`, `AppSpacing`, `AppRadii`, `AppMotion`, `AppShadows`, `AppIcons` Lucide bundle + Plus Jakarta Sans TTFs) + all 14 `Rk*` reusable components incl. `RkKeypad`; (2) `Style` (`Regular` vs `Event`) & `Mode` (`System`/`Light`/`Dark`/`High Contrast`) + `Profile > Appearance` with circular reveal; (3) Backend `users.preferences` JSONB migration + `/me` sync; (4) CI hex-color lint check + strict `analysis_options.yaml`; (5) Shared Dart preview fixture + **Widgetbook component catalog** runnable APK/entry | Widget tests for every `Rk*` component + Appearance persistence/event-expiry tests + `dart format` + `flutter analyze` + `pytest` + CI check + phone screenshots |
| **3. Core Screens Restyle** | Restyle Home, Earnings, Spends, Add Sheets (`RkKeypad` + spring), Profile, Login/Register, Onboarding | Golden tests (2 Styles x 2 Modes x shared fixture), `1.3x` overflow pass, device screenshots |
| **4. Launch Experience** | Android 12 native splash match, Rider ride-in scene + time-of-day variants, Render/Neon cold-start 90s backoff tests | Launch timing & simulated 502/503 tests pass + video/screenshots |
| **5. Ride Buddy** | Bezier ride buddy overlay, `MascotRenderer` (Regular + Christmas Santa skin), 40+ curated lines, Appearance toggles | Suppress/idle tests + device screenshot |
| **6. Achievements & Celebrations** | Backend `achievements` table, evaluation rules & API + mobile celebration queue, PNG Share card, Profile badge grid | Pytest for every rule + widget tests + device screenshot |
| **7. Targets Overhaul** | Backend migrations (`priority`, `paused_at`, `recurrence`, `mark-paid`, `smart-set-aside`) + Road-to-goal cards, Overview strip | Pytest math tests + widget tests + device screenshot |
| **8. Polish, Tuning & v1.4.0 Release** | Frame-time profiling on real low-end Android device, APK delta <= 8 MB check, full accessibility & dark/light/high-contrast pass, tag `v1.4.0` | All pytest + flutter test + analyzer + dart format clean + Render env update |
