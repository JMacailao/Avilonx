// Club → Loft readers: the club's RFID readers, online or not, last seen, the
// owner and taps waiting to be sent.
import 'package:material_ui/material_ui.dart';

import '../../api.dart';
import '../../format.dart';
import '../../widgets/common.dart';

class ReadersScreen extends StatefulWidget {
  const ReadersScreen({super.key, this.club});
  final String? club;

  @override
  State<ReadersScreen> createState() => _ReadersScreenState();
}

class _ReadersScreenState extends State<ReadersScreen> {
  List<Map<String, dynamic>> _readers = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Api.readers();
      if (mounted) {
        setState(() {
          _readers = r;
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
          AvHeader(title: 'Loft readers', club: widget.club, subtitle: '${_readers.where((r) => r['is_online'] == true).length} of ${_readers.length} online', pigeon: 'pigeon-side'),
          if (_error != null) Padding(padding: const EdgeInsets.all(16), child: Note(_error!, kind: NoteKind.bad)),
          if (_readers.isEmpty && _error == null) const Padding(padding: EdgeInsets.all(16), child: Note('No loft readers yet. The Super Admin registers them.')),
          for (final r in _readers)
            ListTile(
              leading: Icon(r['is_online'] == true ? Icons.wifi : Icons.wifi_off, color: r['is_online'] == true ? Colors.green : Colors.grey),
              title: Text('${r['name'] ?? r['serial']}', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text([
                if (r['member_name'] != null) '${r['member_name']}',
                'Last seen ${r['last_seen_at'] == null ? 'never' : phDateTime(r['last_seen_at'], seconds: false)}',
                if ((r['pending_taps'] as num? ?? 0) > 0) '${r['pending_taps']} taps waiting',
              ].join(' · ')),
              trailing: Pill(r['is_online'] == true ? 'Online' : 'Offline', kind: r['is_online'] == true ? NoteKind.ok : NoteKind.warn),
            ),
          const SizedBox(height: 30),
        ]),
      );
}
