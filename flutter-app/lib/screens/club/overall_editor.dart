// Overall results → New / Edit category: name, entry code, standard or knockout,
// and the laps (a race of the club with its cutoff in m/min and its points).
// The same as the category editor on the website.
import 'package:material_ui/material_ui.dart';

import '../../api.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

typedef OverallRaces = Future<List<Map<String, dynamic>>> Function();
typedef OverallSave = Future<Map<String, dynamic>> Function({int? id, required String name, required String code, required String kind, required List<Map<String, dynamic>> laps});
typedef OverallDelete = Future<void> Function(int id);

/// Pops with the saved category's id, or 0 when the category was deleted.
class OverallCategoryScreen extends StatefulWidget {
  const OverallCategoryScreen({super.key, this.category, this.club, this.races, this.save, this.delete});
  final Map<String, dynamic>? category;
  final String? club;
  final OverallRaces? races;
  final OverallSave? save;
  final OverallDelete? delete;

  @override
  State<OverallCategoryScreen> createState() => _OverallCategoryScreenState();
}

class _Lap {
  _Lap(this.raceId, num cutoff, num points) : cutoff = TextEditingController(text: _n(cutoff)), points = TextEditingController(text: _n(points));
  int? raceId;
  final TextEditingController cutoff, points;
  static String _n(num v) => v == v.roundToDouble() ? v.toInt().toString() : '$v';
}

class _OverallCategoryScreenState extends State<OverallCategoryScreen> {
  late final Map<String, dynamic>? _cat = widget.category;
  late final _name = TextEditingController(text: '${_cat?['name'] ?? ''}');
  late final _code = TextEditingController(text: '${_cat?['entry_code'] ?? ''}');
  late String _kind = '${_cat?['kind'] ?? 'standard'}';
  late final List<_Lap> _laps = [
    for (final l in (_cat?['laps'] as List? ?? const [])) _Lap((l as Map)['race_id'] as int?, l['cutoff'] as num? ?? 800, l['points'] as num? ?? 1),
    if ((_cat?['laps'] as List? ?? const []).isEmpty) _Lap(null, 800, 1),
  ];
  late final Future<List<Map<String, dynamic>>> _races = (widget.races ?? Api.clubRaces)();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    for (final l in _laps) {
      l.cutoff.dispose();
      l.points.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final saved = await (widget.save ?? Api.saveOverallCategory)(
        id: _cat?['id'] as int?,
        name: _name.text,
        code: _code.text,
        kind: _kind,
        laps: [
          for (final l in _laps) {'race_id': l.raceId ?? 0, 'cutoff': num.tryParse(l.cutoff.text.trim()), 'points': num.tryParse(l.points.text.trim())},
        ],
      );
      if (mounted) Navigator.of(context).pop(saved['id'] as int);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _delete() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Delete ${_cat!['name']}?'),
        content: const Text('The category is removed. The race results themselves are not changed.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(key: const Key('overall-delete-confirm'), onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await (widget.delete ?? Api.deleteOverallCategory)(_cat!['id'] as int);
      if (mounted) Navigator.of(context).pop(0);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _races,
      builder: (context, snap) {
        final races = snap.data ?? const [];
        return ListView(
          padding: EdgeInsets.zero,
          children: [
            AvHeader(title: _cat == null ? 'New category' : 'Edit ${_cat['name']}', club: widget.club, pigeon: 'pigeon-side'),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    key: const Key('overall-name'),
                    controller: _name,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(labelText: 'Category name', hintText: 'SUPERSET'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('overall-code'),
                    controller: _code,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(labelText: 'Entry code', hintText: 'SS', helperText: 'The code in the entry remarks (CR/SS counts for CR and SS).'),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: const Key('overall-kind'),
                    isExpanded: true,
                    initialValue: _kind,
                    decoration: const InputDecoration(labelText: 'Type'),
                    items: const [
                      DropdownMenuItem(value: 'standard', child: Text('Standard (points)')),
                      DropdownMenuItem(value: 'knockout', child: Text('Knockout (below cutoff = K.O.)')),
                    ],
                    onChanged: (v) => setState(() => _kind = v ?? 'standard'),
                  ),
                  const SizedBox(height: 16),
                  if (snap.hasError) Note(errorText(snap.error!), kind: NoteKind.bad),
                  if (snap.connectionState != ConnectionState.done)
                    const Center(
                      child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()),
                    ),
                  for (final (i, lap) in _laps.indexed)
                    Padding(
                      key: Key('overall-lap-$i'),
                      padding: const EdgeInsets.only(bottom: 10),
                      child: SectionCard(
                        title: 'Lap ${i + 1}',
                        icon: Icons.flag_outlined,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            DropdownButtonFormField<int>(
                              key: Key('overall-lap-race-$i'),
                              isExpanded: true,
                              initialValue: races.any((r) => r['id'] == lap.raceId) ? lap.raceId : null,
                              decoration: const InputDecoration(labelText: 'Race'),
                              items: [
                                for (final r in races)
                                  DropdownMenuItem(
                                    value: r['id'] as int,
                                    child: Text(
                                      '${r['name']}${r['lap'] != null ? ' · lap ${r['lap']}' : ''}${r['is_practice'] == true || r['is_practice'] == 1 ? ' (practice)' : ''}',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              onChanged: (v) => setState(() => lap.raceId = v),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    key: Key('overall-lap-cutoff-$i'),
                                    controller: lap.cutoff,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    decoration: const InputDecoration(labelText: 'Cutoff m/min'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: TextField(
                                    key: Key('overall-lap-points-$i'),
                                    controller: lap.points,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    decoration: const InputDecoration(labelText: 'Points'),
                                  ),
                                ),
                                if (_laps.length > 1)
                                  IconButton(
                                    key: Key('overall-lap-remove-$i'),
                                    tooltip: 'Remove lap',
                                    icon: const Icon(Icons.delete_outline, color: AvColors.bad),
                                    onPressed: () => setState(() => _laps.removeAt(i)),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 4),
                  OutlinedButton.icon(
                    key: const Key('overall-lap-add'),
                    onPressed: () => setState(() => _laps.add(_Lap(null, num.tryParse(_laps.last.cutoff.text) ?? 800, num.tryParse(_laps.last.points.text) ?? 1))),
                    icon: const Icon(Icons.add),
                    label: const Text('Add lap'),
                  ),
                  const SizedBox(height: 16),
                  if (_error != null) Note(_error!, kind: NoteKind.bad),
                  FilledButton(key: const Key('overall-save'), onPressed: _busy ? null : _save, child: Text(_cat == null ? 'Create and compute' : 'Save and compute')),
                  if (_cat != null) ...[
                    const SizedBox(height: 8),
                    TextButton(
                      key: const Key('overall-delete'),
                      onPressed: _busy ? null : _delete,
                      style: TextButton.styleFrom(foregroundColor: AvColors.bad),
                      child: const Text('Delete category'),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    ),
  );
}
