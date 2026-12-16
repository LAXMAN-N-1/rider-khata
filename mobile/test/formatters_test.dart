import 'package:flutter_test/flutter_test.dart';

import 'package:rider_khata/core/api/generated_models.dart';
import 'package:rider_khata/core/formatters.dart';

void main() {
  group('MoneyFormatter (integer paise)', () {
    test('parses decimal strings without floating-point errors', () {
      expect(MoneyFormatter.parsePaise('0.00'), 0);
      expect(MoneyFormatter.parsePaise('1000'), 100000);
      expect(MoneyFormatter.parsePaise('650.5'), 65050);
      expect(MoneyFormatter.parsePaise('19.99'), 1999);
      expect(MoneyFormatter.parsePaise('-250.75'), -25075);
      expect(MoneyFormatter.parsePaise(null), 0);
    });

    test('converts paise back to 2-decimal API string', () {
      expect(MoneyFormatter.paiseToApiString(0), '0.00');
      expect(MoneyFormatter.paiseToApiString(65050), '650.50');
      expect(MoneyFormatter.paiseToApiString(-505), '-5.05');
    });

    test('formats Indian grouping (1,23,456) accurately', () {
      expect(MoneyFormatter.formatInr(0), '₹0');
      expect(MoneyFormatter.formatInr(100000), '₹1,000');
      expect(MoneyFormatter.formatInr(12345600), '₹1,23,456');
      expect(MoneyFormatter.formatInr(500000000), '₹50,00,000');
      expect(MoneyFormatter.formatInr(7488), '₹75');
      expect(MoneyFormatter.formatInr(65050), '₹651');
      expect(MoneyFormatter.formatInr(65050, showDecimals: true), '₹650.50');
      expect(MoneyFormatter.formatInr(75000, showPlusSign: true), '+₹750');
      expect(MoneyFormatter.formatInr(-25000), '-₹250');
    });

    test('formats Indian grouping while typing and parses digits', () {
      final formatter = IndianAmountInputFormatter();
      final result = formatter.formatEditUpdate(
        const TextEditingValue(text: ''),
        const TextEditingValue(text: '125000'),
      );
      expect(result.text, '1,25,000');
      expect(MoneyFormatter.parsePaise(result.text), 12500000);
    });
  });

  group('IstDateHelper', () {
    test('formats friendly dates and 12-hour reminder time', () {
      final today = IstDateHelper.todayIstString();
      expect(IstDateHelper.formatFriendlyDate(today), startsWith('Today, '));
      expect(IstDateHelper.formatFriendlyDate('2026-12-16'), contains('16 Dec'));
      expect(IstDateHelper.format12Hour('21:00:00'), '9:00 PM');
      expect(IstDateHelper.format12Hour('09:30'), '9:30 AM');
    });
  });

  group('PhoneHelper', () {
    test('normalizes valid Indian mobile numbers and rejects invalid ones', () {
      expect(PhoneHelper.normalizeOrNull('+91 98765-43210'), '9876543210');
      expect(PhoneHelper.normalizeOrNull('09876543210'), '9876543210');
      expect(PhoneHelper.normalizeOrNull('6123456789'), '6123456789');
      expect(PhoneHelper.normalizeOrNull('5123456789'), isNull);
      expect(PhoneHelper.normalizeOrNull('98765'), isNull);
    });
  });

  group('Generated OpenAPI models', () {
    test('UserOut parses daily_goal string into integer paise', () {
      final user = UserOut.fromJson({
        'id': '00000000-0000-0000-0000-000000000001',
        'name': 'Ramesh',
        'phone': '9876543210',
        'zomato_id': 'ZOM123',
        'daily_goal': '1250.50',
        'reminder_enabled': true,
        'reminder_time': '22:00:00',
        'created_at': '2026-12-15T10:00:00Z',
        'updated_at': '2026-12-15T10:00:00Z',
      });

      expect(user.dailyGoalPaise, 125050);
      expect(MoneyFormatter.formatInr(user.dailyGoalPaise), '₹1,251');
      expect(MoneyFormatter.formatInr(user.dailyGoalPaise, showDecimals: true), '₹1,250.50');
    });
  });
}
