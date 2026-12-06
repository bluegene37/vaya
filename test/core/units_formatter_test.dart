import 'package:flutter_test/flutter_test.dart';
import 'package:vaya/core/utils/units_formatter.dart';
import 'package:vaya/domain/models/enums.dart';

void main() {
  group('UnitsFormatter', () {
    test('formats speed in metric and imperial', () {
      // 27.7778 m/s = 100 km/h ~ 62 mph
      expect(UnitsFormatter.formatSpeed(27.7778, UnitSystem.metric), '100 km/h');
      expect(UnitsFormatter.formatSpeed(27.7778, UnitSystem.imperial), '62 mph');
    });

    test('formats distance in metric and imperial', () {
      expect(UnitsFormatter.formatDistance(12460, UnitSystem.metric), '12.5 km');
      expect(UnitsFormatter.formatDistance(12460, UnitSystem.imperial), '7.7 mi');
      expect(UnitsFormatter.formatDistance(125400, UnitSystem.metric), '125 km');
    });

    test('formats altitude in metric and imperial', () {
      expect(UnitsFormatter.formatAltitude(100, UnitSystem.metric), '100 m');
      expect(UnitsFormatter.formatAltitude(100, UnitSystem.imperial), '328 ft');
    });

    test('formats durations under and over one hour', () {
      expect(UnitsFormatter.formatDuration(75), '01:15');
      expect(UnitsFormatter.formatDuration(3665), '01:01:05');
    });
  });
}
