// Club → Overview: the club at a glance (members, races, credits) and the
// latest races.
import 'package:material_ui/material_ui.dart';

import '../../api.dart';
import '../../format.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

class OverviewScreen extends StatefulWidget {
  const OverviewScreen({super.key, this.club});
  final String? club;

  @override
  State<OverviewScreen> createState() => _OverviewScreenState();
}

class _OverviewScreenState extends State<OverviewScreen> {
  int _members = 0, _points = 0;
  List<Map<String, dynamic>> _races = [];
  Map<String, dynamic>? _credit;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait([Api.membersFull(), Api.racePoints(), Api.clubRaces()]);
      final credit = await Api.creditStatus();
      if (!mounted) return;
      setState(() {
        _members = r[0].length;
        _points = r[1].length;
        _races = r[2];
        _credit = credit;
        _error = null;
      });
    } catch (error) {
      if (mounted) setState(() => _error = errorText(error));
    }
  }

  Widget _stat(String label, String value, IconData icon) => Expanded(
        child: Card(
          margin: const EdgeInsets.all(4),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, color: AvColors.blue),
              const SizedBox(height: 8),
              Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AvColors.ink)),
              Text(label, style: const TextStyle(color: AvColors.muted, fontSize: 13)),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final open = _races.where((r) => r['status'] == 'open').length;
    final balance = (_credit?['balance'] as num?)?.toDouble();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: EdgeInsets.zero, children: [
        AvHeader(title: 'Overview', club: widget.club, subtitle: 'Your club at a glance', pigeon: 'pigeon-side'),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (_error != null) Note(_error!, kind: NoteKind.bad),
            Row(children: [_stat('Members', '$_members', Icons.groups_outlined), _stat('Race points', '$_points', Icons.place_outlined)]),
            Row(children: [_stat('Races', '${_races.length}', Icons.emoji_events_outlined), _stat('Open now', '$open', Icons.timer_outlined)]),
            if (balance != null) Row(children: [_stat('Credits', balance.toStringAsFixed(0), Icons.account_balance_wallet_outlined), _stat('Birds left', '${_credit?['birds_left'] ?? '—'}', Icons.flutter_dash)]),
            const SizedBox(height: 12),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Text('Recent races', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
            for (final r in _races.take(5))
              ListTile(
                title: Text('${r['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${r['release_location'] ?? ''} · ${r['release_at_utc'] == null ? 'release not set' : phDateTime(r['release_at_utc'], seconds: false)}'),
                trailing: Pill('${r['status']}', kind: r['status'] == 'open' ? NoteKind.ok : r['status'] == 'closed' ? NoteKind.bad : NoteKind.warn),
              ),
          ]),
        ),
      ]),
    );
  }
}
