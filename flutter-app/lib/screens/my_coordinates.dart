// My coordinates: stand at the loft (or release point) outdoors and press the
// button; the phone's GPS is read for about 20 seconds and the best spot is
// shown as degrees, minutes and seconds (seconds to 2 decimals), e.g.
// N 12°52'46.27"  E 121°26'54.00".
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../coordinates.dart';
import '../theme.dart';
import '../widgets/common.dart';

class MyCoordinatesScreen extends StatefulWidget {
  const MyCoordinatesScreen({super.key, this.club});
  final String? club;

  @override
  State<MyCoordinatesScreen> createState() => _MyCoordinatesScreenState();
}

class _MyCoordinatesScreenState extends State<MyCoordinatesScreen> {
  StreamSubscription<Position>? _watch;
  Timer? _timer;
  final List<Fix> _samples = [];
  Fix? _fix;
  String _status = 'Stand at the spot, outdoors, with Location (GPS) on. Then press Get my coordinates.';
  bool _reading = false;

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  void _stop() {
    _watch?.cancel();
    _watch = null;
    _timer?.cancel();
  }

  Future<void> _start() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return setState(() => _status = 'Location is off. Turn on Location (GPS) in the phone settings.');
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        return setState(() => _status = 'Location permission was refused. Allow it for AvilonX in the phone settings.');
      }
    } catch (error) {
      return setState(() => _status = 'Could not use the location: $error');
    }
    _samples.clear();
    setState(() {
      _reading = true;
      _fix = null;
      _status = 'Reading the GPS… keep the phone still for about 20 seconds.';
    });
    _watch = Geolocator.getPositionStream(locationSettings: const LocationSettings(accuracy: LocationAccuracy.best, distanceFilter: 0)).listen((p) {
      _samples.add(Fix(p.latitude, p.longitude, p.accuracy));
      if (mounted) setState(() => _fix = bestFix(_samples));
    }, onError: (Object error) {
      _stop();
      if (mounted) {
        setState(() {
          _reading = false;
          _status = 'Could not read the GPS. Try again outdoors.';
        });
      }
    });
    _timer = Timer(const Duration(seconds: 20), () {
      _stop();
      final fix = bestFix(_samples);
      if (!mounted) return;
      setState(() {
        _reading = false;
        _fix = fix;
        _status = fix == null
            ? 'No GPS reading. Try again outdoors, away from buildings.'
            : fix.accuracy <= 10
                ? 'Done: about ${fix.accuracy.round()} m accurate (${fix.readings} readings).'
                : 'Done, but only about ${fix.accuracy.round()} m accurate. Try again in an open place for a better reading.';
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final fix = _fix;
    final lat = dmsText(fix?.latitude, latitude: true), lng = dmsText(fix?.longitude, latitude: false);
    return ListView(padding: EdgeInsets.zero, children: [
      AvHeader(title: 'My coordinates', club: widget.club, subtitle: 'Your exact spot from the phone GPS', pigeon: 'pigeon-side'),
      Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SectionCard(
            title: 'Coordinates',
            icon: Icons.my_location,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SelectableText(lat, key: const Key('coords-lat'), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AvColors.blueDeep)),
              SelectableText(lng, key: const Key('coords-lng'), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AvColors.blueDeep)),
              if (fix != null) ...[
                const SizedBox(height: 6),
                SelectableText('Decimal: ${fix.latitude.toStringAsFixed(7)}, ${fix.longitude.toStringAsFixed(7)}', style: const TextStyle(color: AvColors.muted)),
                Text('Accuracy about ${fix.accuracy.round()} m', style: const TextStyle(color: AvColors.muted)),
              ],
              const SizedBox(height: 12),
              Note(_status, kind: _reading ? NoteKind.info : (fix != null && fix.accuracy <= 10 ? NoteKind.ok : NoteKind.info)),
              const SizedBox(height: 12),
              MainButton(label: _reading ? 'Reading the GPS…' : 'Get my coordinates', icon: Icons.gps_fixed, busy: _reading, onPressed: _reading ? null : _start),
              if (fix != null && !_reading) ...[
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: '$lat  $lng'));
                        showMessage(context, 'Coordinates copied.');
                      },
                      icon: const Icon(Icons.copy),
                      label: const Text('Copy'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => launchUrl(Uri.parse('https://www.google.com/maps?q=${fix.latitude.toStringAsFixed(7)},${fix.longitude.toStringAsFixed(7)}'), mode: LaunchMode.externalApplication),
                      icon: const Icon(Icons.map_outlined),
                      label: const Text('Map'),
                    ),
                  ),
                ]),
              ],
            ]),
          ),
        ]),
      ),
    ]);
  }
}
