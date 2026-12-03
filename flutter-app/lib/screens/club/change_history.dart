// Club → Change history: the last 200 changes to races, entries, clockings and
// birds (who, when, what changed), like the website's History page.
import 'package:material_ui/material_ui.dart';

import '../../api.dart';
import '../../club_admin_logic.dart';
import '../../format.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

class ChangeHistoryScreen extends StatefulWidget {
  const ChangeHistoryScreen({super.key, this.club, this.load});
  final String? club;
  /// For tests: where the rows come from (default: the server).
  final Future<List<Map<String, dynamic>>> Function()? load;

  @override
  State<ChangeHistoryScreen> createState() => _ChangeHistoryScreenState();
}

class _ChangeHistoryScreenState extends State<ChangeHistoryScreen> {
  List<Map<String, dynamic>> _rows = [];
  String? _error;
  bool _loading = true;
  String _filter = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await (widget.load ?? Api.history)();
      if (mounted) {
        setState(() {
          _rows = r;
          _error = null;
          _loading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = errorText(error);
          _loading = false;
        });
      }
    }
  }

  static const _filters = {'': 'All', 'races': 'Races', 'race_entries': 'Entries', 'clock_events': 'Clockings', 'pigeons': 'Birds'};

  @override
  Widget build(BuildContext context) {
    final shown = _filter.isEmpty ? _rows : _rows.where((r) => r['table_name'] == _filter).toList();
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: EdgeInsets.zero, children: [
          AvHeader(title: 'Change history', club: widget.club, subtitle: 'The last ${_rows.length} changes', pigeon: 'pigeon-side'),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: Row(children: [
              for (final f in _filters.entries)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(label: Text(f.value), selected: _filter == f.key, onSelected: (_) => setState(() => _filter = f.key)),
                ),
            ]),
          ),
          if (_loading) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator())),
          if (_error != null) Padding(padding: const EdgeInsets.all(16), child: Note(_error!, kind: NoteKind.bad)),
          if (!_loading && _error == null && shown.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Note('No changes yet.')),
          for (final r in shown) _row(r),
          const SizedBox(height: 30),
        ]),
      ),
    );
  }

  Widget _row(Map<String, dynamic> r) {
    final changes = historyChanges(r);
    final what = historyWhat(r);
    final (icon, color) = switch (r['action']) {
      'insert' => (Icons.add_circle_outline, AvColors.ok),
      'delete' => (Icons.remove_circle_outline, AvColors.bad),
      _ => (Icons.edit_outlined, AvColors.blue),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(what.isEmpty ? historyTitle(r) : '${historyTitle(r)} · $what', style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text('${r['changed_by_name'] ?? 'Unknown'} · ${phDateTime(r['changed_at'], seconds: false)}', style: const TextStyle(color: AvColors.muted, fontSize: 12.5)),
                for (final c in changes) Padding(padding: const EdgeInsets.only(top: 3), child: Text(c, style: const TextStyle(fontSize: 13))),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
