import 'package:rider_khata/events/christmas/christmas_theme.dart';
import 'package:rider_khata/events/event_theme.dart';

/// Central registry of scheduled seasonal themes.
/// Add future event definitions (e.g. `newYear2027Event`) here.
class EventRegistry {
  EventRegistry._();

  static final List<EventTheme> all = <EventTheme>[
    christmas2026Event,
  ];
}
