// Coordinates as degrees, minutes and seconds (seconds to 2 decimals), and the
// best spot from many GPS readings: same as the website (my-coordinates.js).

/// 12.879519, latitude → N 12°52'46.27"
String dmsText(double? value, {required bool latitude}) {
  if (value == null || !value.isFinite) return '—';
  final total = (value.abs() * 3600 * 100).round() / 100;
  final degrees = total ~/ 3600, minutes = (total - degrees * 3600) ~/ 60;
  final seconds = (total - degrees * 3600 - minutes * 60).toStringAsFixed(2).padLeft(5, '0');
  final hemisphere = latitude ? (value < 0 ? 'S' : 'N') : (value < 0 ? 'W' : 'E');
  return '$hemisphere $degrees°${minutes.toString().padLeft(2, '0')}\'$seconds"';
}

class Fix {
  const Fix(this.latitude, this.longitude, this.accuracy, [this.readings = 1]);
  final double latitude, longitude, accuracy;
  final int readings;
}

/// Only readings close to the best accuracy count, each weighted by 1 / accuracy².
Fix? bestFix(List<Fix> samples) {
  final good = samples.where((x) => x.latitude.isFinite && x.longitude.isFinite && x.accuracy > 0).toList();
  if (good.isEmpty) return null;
  final best = good.map((x) => x.accuracy).reduce((a, b) => a < b ? a : b);
  final limit = best * 1.5 > best + 3 ? best * 1.5 : best + 3;
  final used = good.where((x) => x.accuracy <= limit).toList();
  var w = 0.0, lat = 0.0, lng = 0.0;
  for (final x in used) {
    final k = 1 / (x.accuracy * x.accuracy);
    w += k;
    lat += x.latitude * k;
    lng += x.longitude * k;
  }
  return Fix(lat / w, lng / w, best, used.length);
}

/// A coordinate in parts: hemisphere (N/E = positive), degrees, minutes,
/// seconds (2 decimals), e.g. 12.879519 → (true, 12, 52, '46.27').
({bool positive, int degrees, int minutes, String seconds}) dmsParts(double value) {
  final total = (value.abs() * 3600 * 100).round() / 100;
  final degrees = total ~/ 3600, minutes = (total - degrees * 3600) ~/ 60;
  return (positive: value >= 0, degrees: degrees, minutes: minutes, seconds: (total - degrees * 3600 - minutes * 60).toStringAsFixed(2));
}

/// Degrees, minutes and seconds typed in → decimal degrees, or null when not
/// valid (degrees up to 90 or 180, minutes and seconds under 60).
double? dmsToDecimal({required bool positive, required String degrees, required String minutes, required String seconds, required bool latitude}) {
  final d = int.tryParse(degrees.trim()), m = minutes.trim().isEmpty ? 0 : int.tryParse(minutes.trim()), s = seconds.trim().isEmpty ? 0.0 : double.tryParse(seconds.trim());
  if (d == null || m == null || s == null || d < 0 || m < 0 || m >= 60 || s < 0 || s >= 60) return null;
  final value = d + m / 60 + s / 3600;
  if (value > (latitude ? 90 : 180)) return null;
  return double.parse((positive ? value : -value).toStringAsFixed(7));
}
