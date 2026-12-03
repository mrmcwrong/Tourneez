import 'package:flutter/painting.dart';

/// True when two kits would be hard to tell apart on the field.
bool jerseysAreConfusing(int a, int b) {
  final ca = HSVColor.fromColor(Color(a));
  final cb = HSVColor.fromColor(Color(b));
  final hue = _hueDistance(ca.hue, cb.hue);
  final satClose = (ca.saturation - cb.saturation).abs() < 0.4;
  final valClose = (ca.value - cb.value).abs() < 0.28;
  if (hue < 22 && satClose && valClose) return true;
  final bothDark = ca.value < 0.42 && cb.value < 0.42;
  if (bothDark && hue < 55) return true;
  final bothPale =
      ca.value > 0.78 &&
      cb.value > 0.78 &&
      ca.saturation < 0.28 &&
      cb.saturation < 0.28;
  if (bothPale) return true;
  return false;
}

/// Kits a team has actually saved, in home / away / third / fourth order.
List<int> ownedKits({
  required int colorArgb,
  int? homeJerseyArgb,
  int? awayJerseyArgb,
  int? thirdJerseyArgb,
  int? fourthJerseyArgb,
}) {
  final raw = <int>[
    resolveHomeKit(colorArgb: colorArgb, homeJerseyArgb: homeJerseyArgb),
    resolveAwayKit(colorArgb: colorArgb, awayJerseyArgb: awayJerseyArgb),
    ?thirdJerseyArgb,
    ?fourthJerseyArgb,
  ];
  final seen = <int>{};
  final kits = <int>[];
  for (final kit in raw) {
    if (seen.add(kit & 0xFFFFFF)) kits.add(kit);
  }
  return kits;
}

/// First readable pair drawn only from each team's saved kits.
/// Prefers the kits already on the fixture, then later kits.
({int home, int away})? pickContrastingKits({
  required List<int> homeKits,
  required List<int> awayKits,
  int? preferHome,
  int? preferAway,
}) {
  if (homeKits.isEmpty || awayKits.isEmpty) return null;
  List<int> ordered(List<int> kits, int? prefer) {
    if (prefer == null) return kits;
    final rgb = prefer & 0xFFFFFF;
    return [
      ...kits.where((kit) => (kit & 0xFFFFFF) == rgb),
      ...kits.where((kit) => (kit & 0xFFFFFF) != rgb),
    ];
  }

  for (final home in ordered(homeKits, preferHome)) {
    for (final away in ordered(awayKits, preferAway)) {
      if (!jerseysAreConfusing(home, away)) {
        return (home: home, away: away);
      }
    }
  }
  return null;
}

/// Default away kit when a team has not chosen one.
int alternateKit(int primaryArgb) {
  final hsv = HSVColor.fromColor(Color(primaryArgb));
  final flipped = hsv.withValue(hsv.value > 0.55 ? 0.16 : 0.92);
  return _argb(flipped.toColor());
}

int resolveHomeKit({required int colorArgb, int? homeJerseyArgb}) =>
    homeJerseyArgb ?? colorArgb;

const defaultAwayKitArgb = 0xFFFFFFFF;

int resolveAwayKit({required int colorArgb, int? awayJerseyArgb}) =>
    awayJerseyArgb ?? defaultAwayKitArgb;

double _hueDistance(double a, double b) {
  final raw = (a - b).abs();
  return raw > 180 ? 360 - raw : raw;
}

int _argb(Color color) {
  final a = (color.a * 255).round() & 0xff;
  final r = (color.r * 255).round() & 0xff;
  final g = (color.g * 255).round() & 0xff;
  final b = (color.b * 255).round() & 0xff;
  return (a << 24) | (r << 16) | (g << 8) | b;
}
