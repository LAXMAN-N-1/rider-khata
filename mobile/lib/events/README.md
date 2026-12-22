# Rider Khata Seasonal Events Engine

The `lib/events/` directory provides a reusable, server-gated seasonal theme engine.

## How it works
1. `EventTheme` (`event_theme.dart`) declares the event `id`, IST-aligned UTC window, light/dark `EventPalette` tokens, display font family, greetings, and active `EventEffect`s.
2. `EventRegistry` (`event_registry.dart`) lists all compiled events.
3. `EventController` (`event_controller.dart`):
   - Computes effective UTC time from `GET /api/v1/app/config` (`server_time`) plus a monotonic high-water timestamp cached in `SharedPreferences` so device clock tampering cannot keep an expired theme alive.
   - Reads the server kill switch and window overrides from `config.events`.
   - Applies automatic expiry with a scheduled timer at the end boundary (e.g., `2026-12-31 00:00:00 IST`) so the normal theme smoothly fades back without an app update.
   - Respects user preferences (`Festive theme`, `Festive sounds`) and system accessibility (`MediaQuery.disableAnimations`).

## Adding a new event (e.g. New Year 2027)
1. Create `lib/events/new_year/new_year_theme.dart` with a new `EventTheme` (`id: 'new_year_2027'`).
2. Add it to `EventRegistry.all` in `lib/events/event_registry.dart` and expose its kill switch entry in `backend/app/routers/app_info.py`.

## Removing Christmas 2026 cleanly
1. Remove `christmas2026Event` from `EventRegistry.all`.
2. Delete `mobile/lib/events/christmas/` and `mobile/assets/events/christmas/` (and remove its `pubspec.yaml` asset/font entries).
3. Remove `christmas_*` settings/event entry from `backend/app/core/config.py` and `backend/app/routers/app_info.py`.
