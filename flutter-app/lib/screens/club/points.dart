// Club → Race points: the release points (location, sector North / South and
// coordinates). Races take their release point from here.
import 'package:material_ui/material_ui.dart';

import '../../api.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

class PointsScreen extends StatefulWidget {
  const PointsScreen({super.key, this.club});
  final String? club;

  @override
  State<PointsScreen> createState() => _PointsScreenState();
}

class _PointsScreenState extends State<PointsScreen> {
  List<Map<String, dynamic>> _points = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await Api.racePoints();
      if (mounted) {
        setState(() {
          _points = p;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = errorText(error));
    }
  }

  Future<void> _open([Map<String, dynamic>? point]) async {
    final location = TextEditingController(text: '${point?['location'] ?? ''}'), description = TextEditingController(text: '${point?['description'] ?? ''}');
    final lat = TextEditingController(text: '${point?['latitude'] ?? ''}'), lng = TextEditingController(text: '${point?['longitude'] ?? ''}');
    var sector = '${point?['sector'] ?? 'North'}';
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.viewInsetsOf(context).bottom + 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(point == null ? 'New race point' : 'Edit race point', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            TextField(key: const Key('point-location'), controller: location, decoration: const InputDecoration(labelText: 'Location *')),
            const SizedBox(height: 10),
            TextField(controller: description, decoration: const InputDecoration(labelText: 'Description')),
            const SizedBox(height: 10),
            SegmentedButton<String>(
              segments: const [ButtonSegment(value: 'North', label: Text('North')), ButtonSegment(value: 'South', label: Text('South'))],
              selected: {sector},
              onSelectionChanged: (s) => setSheet(() => sector = s.first),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: TextField(controller: lat, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: const InputDecoration(labelText: 'Latitude *'))),
              const SizedBox(width: 10),
              Expanded(child: TextField(controller: lng, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: const InputDecoration(labelText: 'Longitude *'))),
            ]),
            const SizedBox(height: 14),
            Row(children: [
              if (point != null)
                TextButton(
                  onPressed: () async {
                    try {
                      await Api.deleteRacePoint((point['id'] as num).toInt());
                      if (context.mounted) Navigator.pop(context, true);
                    } catch (error) {
                      if (context.mounted) showMessage(context, errorText(error), error: true);
                    }
                  },
                  child: const Text('Delete', style: TextStyle(color: AvColors.bad)),
                ),
              const Spacer(),
              FilledButton(
                onPressed: () async {
                  final la = double.tryParse(lat.text.trim()), lo = double.tryParse(lng.text.trim());
                  if (location.text.trim().length < 2 || la == null || lo == null || la.abs() > 90 || lo.abs() > 180) {
                    return showMessage(context, 'Enter the location and decimal coordinates.', error: true);
                  }
                  try {
                    await Api.saveRacePoint((point?['id'] as num?)?.toInt(),
                        {'location': location.text.trim(), 'description': description.text.trim().isEmpty ? null : description.text.trim(), 'sector': sector, 'latitude': la, 'longitude': lo});
                    if (context.mounted) Navigator.pop(context, true);
                  } catch (error) {
                    if (context.mounted) showMessage(context, errorText(error), error: true);
                  }
                },
                child: const Text('Save'),
              ),
            ]),
          ]),
        ),
      ),
    );
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        floatingActionButton: FloatingActionButton.extended(key: const Key('add-point'), onPressed: () => _open(), icon: const Icon(Icons.add_location_alt), label: const Text('New point')),
        body: RefreshIndicator(
          onRefresh: _load,
          child: ListView(padding: EdgeInsets.zero, children: [
            AvHeader(title: 'Race points', club: widget.club, subtitle: '${_points.length} release points', pigeon: 'pigeon-side'),
            if (_error != null) Padding(padding: const EdgeInsets.all(16), child: Note(_error!, kind: NoteKind.bad)),
            for (final p in _points)
              ListTile(
                leading: const Icon(Icons.place, color: AvColors.blueDeep),
                title: Text('${p['location']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${p['sector']} · ${p['latitude']}, ${p['longitude']}'),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () => _open(p),
              ),
            const SizedBox(height: 90),
          ]),
        ),
      );
}
