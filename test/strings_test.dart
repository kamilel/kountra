import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/l10n/plural.dart';

void main() {
  final en = AppStrings(const Locale('en'));
  final lt = AppStrings(const Locale('lt'));

  test('both languages have exactly the same texts (nothing missing)', () {
    expect(AppStrings.keysOf('lt'), AppStrings.keysOf('en'));
  });

  test('Lithuanian plural forms', () {
    String f(int n) => ltPlural(n, one: 'one', few: 'few', many: 'many');
    expect([1, 21, 101].map(f), everyElement('one'));
    expect([2, 9, 22, 34].map(f), everyElement('few'));
    expect([0, 10, 11, 15, 19, 20, 112].map(f), everyElement('many'));
  });

  test('numbers and units', () {
    expect(en.number(1234567), '1,234,567');
    expect(lt.number(1234), '1 234');
    expect(en.units(1), '1 unit');
    expect(en.units(1500), '1,500 units');
    expect(lt.units(1), '1 vienetas');
    expect(lt.units(3), '3 vienetai');
    expect(lt.units(15), '15 vienetų');
  });

  test('money formatting from cents', () {
    expect(en.money(1240), '€12.40');
    expect(en.money(123456), '€1,234.56');
    expect(en.money(5), '€0.05');
    expect(lt.money(1240), '12,40 €');
    expect(lt.money(123456), '1 234,56 €');
    expect(en.money(-600), '-€6.00');
  });

  test('days left', () {
    expect(en.daysLeft(1), '1 day left');
    expect(en.daysLeft(0), 'Due today');
    expect(en.daysLeft(-3), '3 days overdue');
    expect(lt.daysLeft(21), 'Liko 21 diena');
    expect(lt.daysLeft(5), 'Liko 5 dienos');
    expect(lt.daysLeft(12), 'Liko 12 dienų');
  });
}
