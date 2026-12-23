import 'package:flutter/material.dart';

import 'package:rider_khata/widgetbook/widgetbook_catalog.dart';

/// Run directly on device via:
///   flutter run -t lib/widgetbook/main_widgetbook.dart
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const WidgetbookApp());
}
