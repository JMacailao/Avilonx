// Live race display on Clocking (same as the website, assets/js/race-live.js):
// flight time since the release, the time now, the release point and time, the
// member's distance, and the speed if a bird landed at the loft right now.
// Ticks every second on the server's clock, Philippine time.
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../theme.dart';

String _two(int n) => n.toString().padLeft(2, '0');
String _hms(num seconds) {
  final s = seconds < 0 ? 0 : seconds.floor();
  return '${_two(s ~/ 3600)}:${_two(s ~/ 60 % 60)}:${_two(s % 60)}';
}

DateTime? _utc(Object? value) {
  if (value == null) return null;
  final s = '$value'.replaceFirst(' ', 'T');
  return DateTime.tryParse(s.contains(RegExp(r'Z|[+-]\d\d:?\d\d$')) ? s : '${s}Z');
}

/// What the display shows at a moment. race: name, release_location, release_at_utc, status, distance_m.
Map<String, Object>? raceLiveState(Map<String, dynamic>? race, DateTime nowUtc) {
  if (race == null) return null;
  final release = _utc(race['release_at_utc']);
  final distance = (race['distance_m'] as num?)?.toDouble() ?? double.tryParse('${race['distance_m']}');
  final hasDistance = distance != null && distance > 0;
  final released = release != null && !release.isAfter(nowUtc);
  final seconds = release == null ? null : (released ? nowUtc.difference(release) : release.difference(nowUtc)).inMilliseconds / 1000;
  final mpm = released && hasDistance && seconds! >= 1 ? distance / (seconds / 60) : null;
  final ph = nowUtc.add(const Duration(hours: 8));
  String releaseText(DateTime r) {
    final p = r.toUtc().add(const Duration(hours: 8)), h = p.hour % 12 == 0 ? 12 : p.hour % 12;
    return '$h:${_two(p.minute)} ${p.hour < 12 ? 'AM' : 'PM'}';
  }

  return {
    'flight': seconds == null ? '--:--:--' : _hms(seconds),
    'flightLabel': released ? 'FLIGHT TIME' : release != null ? 'UNTIL RELEASE' : 'RELEASE TIME NOT SET',
    'live': released && race['status'] == 'open',
    'closed': race['status'] == 'closed',
    'now': '${_two(ph.hour)}:${_two(ph.minute)}:${_two(ph.second)}',
    'date': '${_two(ph.month)}-${_two(ph.day)}-${ph.year}',
    'place': '${race['release_location'] ?? 'Release point'}'.toUpperCase(),
    'released': release == null ? '' : '${released ? 'RELEASED' : 'RELEASE'} ${releaseText(release)}',
    'race': '${race['name'] ?? ''}',
    'distance': hasDistance ? '${(distance / 1000).toStringAsFixed(3)} km' : 'Distance not set',
    'speed': mpm == null ? '—' : mpm.toStringAsFixed(3),
    'kmh': mpm == null ? '—' : (mpm * 60 / 1000).toStringAsFixed(1),
  };
}

class RaceLive extends StatefulWidget {
  const RaceLive({super.key, required this.race, this.now, this.camera = false});
  final Map<String, dynamic>? race;
  /// Inside the camera box (the website's is-camera): no card of its own, the
  /// race at the top and the speed at the bottom, the scan frame between them.
  final bool camera;
  /// Tests: a fixed time instead of the server's clock.
  final DateTime Function()? now;

  @override
  State<RaceLive> createState() => _RaceLiveState();
}

class _RaceLiveState extends State<RaceLive> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = raceLiveState(widget.race, widget.now?.call() ?? DateTime.now().toUtc().add(Backend.serverOffset));
    if (s == null) return const SizedBox.shrink();
    const white = Colors.white, gold = AvColors.gold;
    final shade = widget.camera ? const [Shadow(color: Color(0xCC000000), blurRadius: 3, offset: Offset(0, 1))] : null;
    TextStyle big(double size, [Color color = white]) => TextStyle(color: color, fontSize: size, fontWeight: FontWeight.w900, fontFeatures: const [FontFeature.tabularFigures()], height: 1.05, shadows: shade);
    final small = TextStyle(color: white, fontSize: 12, fontWeight: FontWeight.w700, shadows: shade);
    final live = s['live'] == true, closed = s['closed'] == true;
    final top = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(fit: BoxFit.scaleDown, child: Text('${s['flight']}', key: const Key('race-live-flight'), style: big(28))),
              Row(children: [
                Flexible(child: Text('${s['flightLabel']}', style: small.copyWith(color: gold, letterSpacing: .6), overflow: TextOverflow.ellipsis)),
                if (live || closed) ...[
                  const SizedBox(width: 8),
                  Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: closed ? const Color(0xFF9AA4B2) : const Color(0xFFFF3B30))),
                  const SizedBox(width: 4),
                  Text(closed ? 'CLOSED' : 'LIVE', style: small.copyWith(fontWeight: FontWeight.w900)),
                ],
              ]),
            ]),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.topRight,
              child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('${s['now']}', style: big(28)),
                Text('${s['date']}', style: small.copyWith(fontSize: 13)),
              ]),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text([s['place'], s['released']].where((x) => '$x'.isNotEmpty).join(' · '),
                    style: TextStyle(color: white, fontSize: 15, fontWeight: FontWeight.w800, shadows: shade), maxLines: 1),
              ),
              Text('${s['race']}', style: small.copyWith(fontSize: 13, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
            ]),
          ),
          const SizedBox(width: 8),
          Text('${s['distance']}', style: TextStyle(color: gold, fontSize: 15, fontWeight: FontWeight.w900, shadows: shade)),
        ]),
    ]);
    final bottom = Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text.rich(TextSpan(children: [
                  TextSpan(text: '${s['speed']}', style: big(28, gold)),
                  TextSpan(text: ' m/min', style: TextStyle(color: white, fontSize: 13, fontWeight: FontWeight.w800, shadows: shade)),
                ]), key: const Key('race-live-speed')),
              ),
              Text('if a bird lands at my loft now', style: small),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text.rich(TextSpan(children: [
              TextSpan(text: '${s['kmh']}', style: big(21)),
              TextSpan(text: ' km/h', style: TextStyle(color: white, fontSize: 13, fontWeight: FontWeight.w800, shadows: shade)),
            ])),
            Text('avilonx.site', style: small.copyWith(color: gold)),
          ]),
        ]);
    if (widget.camera) {
      return Padding(
        key: const Key('race-live'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
        child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.stretch, children: [top, bottom]),
      );
    }
    return Container(
      key: const Key('race-live'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const RadialGradient(center: Alignment(.4, -1), radius: 1.4, colors: [Color(0xFF1D3A7A), AvColors.navy]),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AvColors.ink, width: 3),
        boxShadow: const [BoxShadow(color: AvColors.ink, offset: Offset(5, 5))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [top, const SizedBox(height: 14), bottom]),
    );
  }
}
