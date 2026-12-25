import 'package:flutter_test/flutter_test.dart';
// Gene - Dec, 25, 2026: test NaN/Infinity formatter guards and imperial speed band labels
import 'package:vaya/core/utils/speed_color_ramp.dart';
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

    test('guards NaN and Infinity inputs safely', () {
      expect(UnitsFormatter.formatSpeed(double.nan, UnitSystem.metric), '0 km/h');
      expect(
        UnitsFormatter.formatDistance(double.infinity, UnitSystem.imperial),
        '0.0 mi',
      );
      expect(
        UnitsFormatter.formatAltitude(double.nan, UnitSystem.metric),
        '0 m',
      );
      expect(
        UnitsFormatter.formatAltitude(double.infinity, UnitSystem.imperial),
        '0 ft',
      );
      expect(UnitsFormatter.formatCompassHeading(double.infinity), '--');
      expect(UnitsFormatter.formatGForce(double.nan), '0.00G');
    });

    test('formats SpeedBand range labels for metric and imperial units', () {
      expect(SpeedBand.cruise.rangeLabelFor(UnitSystem.metric), '< 50 km/h');
      expect(SpeedBand.cruise.rangeLabelFor(UnitSystem.imperial), '< 31 mph');
      expect(SpeedBand.peak.rangeLabelFor(UnitSystem.imperial), '81+ mph');
    });
  });
}
