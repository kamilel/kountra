import 'package:flutter_test/flutter_test.dart';

import 'package:production_tracker/widgets/search_field.dart';

void main() {
  test('search ignores case and Lithuanian accents', () {
    expect(matchesQuery('Pagalvės užvalkalas', 'pagalves'), isTrue);
    expect(matchesQuery('Šukė', 'SUK'), isTrue);
    expect(matchesQuery('Apron', '  apr '), isTrue);
    expect(matchesQuery('Apron', 'napkin'), isFalse);
    expect(matchesQuery('Anything', ''), isTrue); // empty search shows everything
  });
}
