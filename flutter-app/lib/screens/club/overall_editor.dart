// Overall results → New / Edit category, the same as the website's editor: name,
// standard or knockout, the number of laps, one minimum speed for all laps, points
// per lap (increase each lap, the same, or custom) and each lap's race. A lap's race
// left on Auto takes the races where birds are entered with the category's remark on
// Race entries, in date order. The birds come from the entry remark linked to the
// category on Entry remarks (shown here, changed there).
import 'package:material_ui/material_ui.dart';

import '../../api.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

typedef OverallRaces = Future<List<Map<String, dynamic>>> Function();
typedef OverallSave = Future<Map<String, dynamic>> Function({int? id, required String name, required String kind, required List<Map<String, dynamic>> laps});
typedef OverallDelete = Future<void> Function(int id);
typedef OverallDuplicate = Future<Map<String, dynamic>> Function(int id);

/// New categories start with this many laps (as on the website).
const newCategoryLaps = 5;

double _round3(num v) => (v * 1000).round() / 1000;
String _n(num v) => v == v.roundToDouble() ? v.toInt().toString() : '${_round3(v)}';

/// Points per lap: 'increase' (start + step each lap), 'same', 'custom' or 'none'
/// (no points: ranked by total speed). A saved category reopens in the mode its
/// points fit.
(String, num, num) pointsModeOf(List<num?> points) {
  if (points.isEmpty) return ('increase', 1.1, 0.1);
  if (points.every((p) => p == null || p == 0)) return ('none', 1.1, 0.1);
  if (points.any((p) => p == null)) return ('custom', 1.1, 0.1);
  final p = [for (final v in points) _round3(v!)];
  if (p.every((v) => v == p.first)) return ('same', p.first, 0.1);
  final step = _round3(p[1] - p[0]);
  if (step > 0 && [for (var i = 0; i < p.length; i++) p[i] == _round3(p[0] + step * i)].every((x) => x)) return ('increase', p.first, step);
  return ('custom', p.first, 0.1);
}

/// Pops with the saved category's id (or its copy's, after Duplicate), or 0 when the
/// category was deleted.
class OverallCategoryScreen extends StatefulWidget {
  const OverallCategoryScreen({super.key, this.category, this.club, this.races, this.save, this.delete, this.duplicate});
  final Map<String, dynamic>? category;
  final String? club;
  final OverallRaces? races;
  final OverallSave? save;
  final OverallDelete? delete;
  final OverallDuplicate? duplicate;

  @override
  State<OverallCategoryScreen> createState() => _OverallCategoryScreenState();
}

class _Lap {
  _Lap(this.raceId, num cutoff, num? points) : cutoff = TextEditingController(text: _n(cutoff)), points = TextEditingController(text: points == null ? '' : _n(points));
  /// null: Auto (from Race entries).
  int? raceId;
  final TextEditingController cutoff, points;
  void dispose() {
    cutoff.dispose();
    points.dispose();
  }
}

class _OverallCategoryScreenState extends State<OverallCategoryScreen> {
  late final Map<String, dynamic>? _cat = widget.category;
  late final _name = TextEditingController(text: '${_cat?['name'] ?? ''}');
  late String _kind = _cat?['kind'] == 'knockout' ? 'knockout' : 'standard';
  late final List<_Lap> _laps = [
    for (final l in (_cat?['laps'] as List? ?? const [])) _Lap(((l as Map)['race_id'] as num?)?.toInt(), l['cutoff'] as num? ?? 800, l['points'] as num?),
    if ((_cat?['laps'] as List? ?? const []).isEmpty)
      for (var i = 0; i < newCategoryLaps; i++) _Lap(null, 800, 1.1),
  ];
  late final _count = TextEditingController(text: '${_laps.length}');
  late final _min = TextEditingController(text: _sameMin());
  late String _mode;
  late final TextEditingController _start, _step;
  late final Future<List<Map<String, dynamic>>> _races = (widget.races ?? Api.clubRaces)();
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final (mode, start, step) = _cat == null ? ('increase', 1.1, 0.1) : pointsModeOf([for (final l in _laps) num.tryParse(l.points.text)]);
    _mode = mode;
    _start = TextEditingController(text: _n(start));
    _step = TextEditingController(text: _n(step));
    if (_cat == null) _fillPoints();
  }

  @override
  void dispose() {
    for (final c in [_name, _count, _min, _start, _step]) {
      c.dispose();
    }
    for (final l in _laps) {
      l.dispose();
    }
    super.dispose();
  }

  /// One minimum speed when every lap has the same ('' when they differ).
  String _sameMin() => _laps.isNotEmpty && _laps.every((l) => l.cutoff.text == _laps.first.cutoff.text) ? _laps.first.cutoff.text : '';

  /// Each lap's points from the mode (Custom leaves them as typed).
  void _fillPoints() {
    if (_mode == 'custom') return;
    if (_mode == 'none') {
      for (final l in _laps) {
        l.points.clear();
      }
      return;
    }
    final start = num.tryParse(_start.text.trim()), step = _mode == 'increase' ? num.tryParse(_step.text.trim()) : 0;
    if (start == null || step == null) return;
    for (final (i, l) in _laps.indexed) {
      l.points.text = _n(_round3(start + step * i));
    }
  }

  _Lap _newLap() {
    final last = _laps.lastOrNull;
    return _Lap(null, num.tryParse(_min.text.trim()) ?? num.tryParse(last?.cutoff.text ?? '') ?? 800, _mode == 'none' ? null : num.tryParse(last?.points.text ?? '') ?? 1);
  }

  /// Number of laps: Auto laps added at the end, or the last ones removed.
  void _setCount(String text) {
    final n = int.tryParse(text.trim());
    if (n == null || n < 1 || n > 20) return;
    setState(() {
      while (_laps.length < n) {
        _laps.add(_newLap());
      }
      while (_laps.length > n) {
        _laps.removeLast().dispose();
      }
      _fillPoints();
    });
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final saved = await (widget.save ?? Api.saveOverallCategory)(
        id: (_cat?['id'] as num?)?.toInt(),
        name: _name.text,
        kind: _kind,
        laps: [
          for (final l in _laps) {'race_id': l.raceId, 'cutoff': num.tryParse(l.cutoff.text.trim()), 'points': num.tryParse(l.points.text.trim())},
        ],
      );
      if (mounted) Navigator.of(context).pop((saved['id'] as num).toInt());
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  /// Duplicate: a copy of the saved category, named "copy 1", "copy 2" …; the list then
  /// opens the copy, so it can be renamed and changed.
  Future<void> _duplicate() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final copy = await (widget.duplicate ?? Api.duplicateOverallCategory)((_cat!['id'] as num).toInt());
      if (!mounted) return;
      showMessage(context, '${copy['name']} made from ${_cat['name']}. Edit it to rename it and change its laps.');
      Navigator.of(context).pop((copy['id'] as num).toInt());
      return;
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
      await (widget.delete ?? Api.deleteOverallCategory)((_cat!['id'] as num).toInt());
      if (mounted) Navigator.of(context).pop(0);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    }
  }

  /// The remark linked on Entry remarks: its birds count.
  Widget _remark() {
    final label = _cat?['remark_label'];
    return Container(
      key: const Key('overall-remark'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: label != null ? AvColors.okBg : AvColors.warnBg, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Entry remark', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AvColors.muted)),
        const SizedBox(height: 2),
        Text(
          label != null
              ? '$label 🏆 birds entered with $label count.${_cat?['remark_hidden'] == true ? ' (Hidden on Race entries)' : ''}'
              : _cat != null
                  ? 'Not linked yet: no bird counts.'
                  : 'Linked after saving.',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        Text(
          label != null
              ? 'Change it on Entry remarks.'
              : _cat != null
                  ? 'Link one on Entry remarks (for example SS → ${_cat['name']}).'
                  : 'Save the category, then link its remark on Entry remarks.',
          style: const TextStyle(fontSize: 12.5, color: AvColors.muted),
        ),
      ]),
    );
  }

  String _autoNote(int i) {
    final auto = _cat?['auto_races'];
    final race = auto is Map ? auto['$i'] : (auto is List && i < auto.length ? auto[i] : null);
    if (race is Map && race['race_name'] != null) return '→ ${race['race_name']} (from Race entries)';
    return 'The ${i == 0 ? 'first' : 'next'} race where you tick ${_cat?['remark_label'] ?? 'the remark'} on Race entries';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _races,
      builder: (context, snap) {
        final races = snap.data ?? const [];
        String raceLabel(Map r) => '${r['name']}${r['lap'] != null ? ' · lap ${r['lap']}' : ''}${r['is_practice'] == true || r['is_practice'] == 1 ? ' (practice)' : ''}';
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
                    maxLength: 80,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(labelText: 'Category name', hintText: 'SUPERSET', counterText: ''),
                  ),
                  const SizedBox(height: 12),
                  _remark(),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: const Key('overall-kind'),
                    isExpanded: true,
                    initialValue: _kind,
                    decoration: const InputDecoration(labelText: 'Type'),
                    items: const [
                      DropdownMenuItem(value: 'standard', child: Text('Standard')),
                      DropdownMenuItem(value: 'knockout', child: Text('Knockout (below the minimum = K.O.)')),
                    ],
                    onChanged: (v) => setState(() => _kind = v ?? 'standard'),
                  ),
                  const SizedBox(height: 12),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: TextField(
                        key: const Key('overall-nlaps'),
                        controller: _count,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Number of laps'),
                        onSubmitted: _setCount,
                        onChanged: _setCount,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        key: const Key('overall-min'),
                        controller: _min,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Minimum speed (all laps)', suffixText: 'm/min', hintText: 'different per lap'),
                        onChanged: (v) {
                          if (v.trim().isEmpty) return;
                          setState(() {
                            for (final l in _laps) {
                              l.cutoff.text = v.trim();
                            }
                          });
                        },
                      ),
                    ),
                  ]),
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Text('Laps on Auto take the races where birds are entered with the remark, in date order.', style: TextStyle(fontSize: 12.5, color: AvColors.muted)),
                  ),
                  const SizedBox(height: 14),
                  SectionCard(
                    title: 'Points per lap',
                    icon: Icons.star_outline,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      DropdownButtonFormField<String>(
                        key: const Key('overall-pmode'),
                        isExpanded: true,
                        initialValue: _mode,
                        decoration: const InputDecoration(labelText: 'How'),
                        items: const [
                          DropdownMenuItem(value: 'increase', child: Text('Increase each lap (1.1, 1.2, 1.3 …)')),
                          DropdownMenuItem(value: 'same', child: Text('Same for every lap')),
                          DropdownMenuItem(value: 'custom', child: Text('Custom (set each lap)')),
                          DropdownMenuItem(value: 'none', child: Text('No points (rank by speed)')),
                        ],
                        onChanged: (v) => setState(() {
                          _mode = v ?? 'increase';
                          _fillPoints();
                        }),
                      ),
                      if (_mode == 'none')
                        const Padding(padding: EdgeInsets.only(top: 8), child: Text('Laps count speed only. Birds are ranked by total speed.'))
                      else if (_mode != 'custom') ...[
                        const SizedBox(height: 10),
                        Row(children: [
                          Expanded(
                            child: TextField(
                              key: const Key('overall-pstart'),
                              controller: _start,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: InputDecoration(labelText: _mode == 'same' ? 'Points' : 'Lap 1 points'),
                              onChanged: (_) => setState(_fillPoints),
                            ),
                          ),
                          if (_mode == 'increase') ...[
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                key: const Key('overall-pstep'),
                                controller: _step,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: const InputDecoration(labelText: 'Add each lap'),
                                onChanged: (_) => setState(_fillPoints),
                              ),
                            ),
                          ],
                        ]),
                      ],
                    ]),
                  ),
                  const SizedBox(height: 14),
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
                            DropdownButtonFormField<int?>(
                              key: Key('overall-lap-race-$i'),
                              isExpanded: true,
                              initialValue: races.any((r) => r['id'] == lap.raceId) ? lap.raceId : null,
                              decoration: const InputDecoration(labelText: 'Race'),
                              items: [
                                const DropdownMenuItem<int?>(value: null, child: Text('Auto (from Race entries)')),
                                for (final r in races) DropdownMenuItem<int?>(value: (r['id'] as num).toInt(), child: Text(raceLabel(r), overflow: TextOverflow.ellipsis)),
                              ],
                              onChanged: (v) => setState(() => lap.raceId = v),
                            ),
                            if (lap.raceId == null)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(_autoNote(i), key: Key('overall-lap-auto-$i'), style: const TextStyle(fontSize: 12.5, color: AvColors.blue)),
                              ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    key: Key('overall-lap-cutoff-$i'),
                                    controller: lap.cutoff,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    decoration: const InputDecoration(labelText: 'Minimum m/min'),
                                    onChanged: (_) => setState(() => _min.text = _sameMin()),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: TextField(
                                    key: Key('overall-lap-points-$i'),
                                    controller: lap.points,
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    decoration: const InputDecoration(labelText: 'Points', hintText: 'speed only'),
                                    // Points typed by hand: the mode becomes Custom (not refilled).
                                    onChanged: (_) => _mode == 'custom' ? null : setState(() => _mode = 'custom'),
                                  ),
                                ),
                                if (_laps.length > 1)
                                  IconButton(
                                    key: Key('overall-lap-remove-$i'),
                                    tooltip: 'Remove lap',
                                    icon: const Icon(Icons.delete_outline, color: AvColors.bad),
                                    onPressed: () => setState(() {
                                      _laps.removeAt(i).dispose();
                                      _count.text = '${_laps.length}';
                                      _fillPoints();
                                    }),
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
                    onPressed: () => setState(() {
                      _laps.add(_newLap());
                      _count.text = '${_laps.length}';
                      _fillPoints();
                    }),
                    icon: const Icon(Icons.add),
                    label: const Text('Add lap'),
                  ),
                  const SizedBox(height: 16),
                  if (_error != null) Note(_error!, kind: NoteKind.bad),
                  FilledButton(key: const Key('overall-save'), onPressed: _busy ? null : _save, child: Text(_cat == null ? 'Create and compute' : 'Save and compute')),
                  if (_cat != null) ...[
                    const SizedBox(height: 8),
                    OutlinedButton(
                      key: const Key('overall-duplicate'),
                      onPressed: _busy ? null : _duplicate,
                      child: const Text('Duplicate'),
                    ),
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
