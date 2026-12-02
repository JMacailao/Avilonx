// Club → Change history: who added, changed or deleted races, entries,
// clockings and birds, and when (latest 200).
import 'package:material_ui/material_ui.dart';

import '../../api.dart';
import '../../format.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

const _tables = {'races': 'Race', 'race_entries': 'Race entry', 'clock_events': 'Clocking', 'pigeons': 'Bird'};
const _actions = {'insert': 'added', 'update': 'changed', 'delete': 'deleted'};

/// A short description of the changed row (name, ring…).
String historyLabel(Map<String, dynamic> row) {
  final data = (row['new_data'] ?? row['old_data']);
  final d = data is Map ? data : const {};
  final what = d['name'] ?? d['pigeon_ring'] ?? d['ring_number'] ?? (row['row_id'] == null ? '' : '#${row['row_id']}');
  return '${_tables[row['table_name']] ?? row['table_name']} ${what ?? ''} ${_actions[row['action']] ?? row['action']}'.replaceAll(RegExp(r'\s+'), ' ').trim();
}

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, this.club});
  final String? club;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<Map<String, dynamic>> _rows = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Api.history();
      if (mounted) {
        setState(() {
          _rows = r;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = errorText(error));
    }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: EdgeInsets.zero, children: [
          AvHeader(title: 'Change history', club: widget.club, subtitle: 'Latest 200 changes', pigeon: 'pigeon-side'),
          if (_error != null) Padding(padding: const EdgeInsets.all(16), child: Note(_error!, kind: NoteKind.bad)),
          for (final r in _rows)
            ListTile(
              leading: Icon(r['action'] == 'delete' ? Icons.delete_outline : r['action'] == 'insert' ? Icons.add_circle_outline : Icons.edit_outlined, color: AvColors.blueDeep),
              title: Text(historyLabel(r), style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${r['changed_by_name'] ?? 'System'} · ${phDateTime(r['changed_at'])}'),
            ),
          const SizedBox(height: 30),
        ]),
      );
}
