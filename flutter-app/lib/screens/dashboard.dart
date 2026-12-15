// My races: welcome, Clock a pigeon, counters, show-up reminders and open races.
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../format.dart';
import '../member_races_logic.dart';
import '../theme.dart';
import '../update.dart';
import '../widgets/common.dart';
import '../widgets/reader_status_card.dart';
import 'member_races.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.profile, this.club, required this.onClock});
  final Profile profile;
  final String? club;
  final VoidCallback onClock;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardData {
  _DashboardData(this.member, this.races, this.entries, this.clocks, this.all);
  final Map<String, dynamic>? member;
  final List<Map<String, dynamic>> races, entries, clocks;
  /// Races of all my clubs (member_races_all); null on an older server.
  final Map<String, dynamic>? all;
}

class _DashboardScreenState extends State<DashboardScreen> {
  late Future<_DashboardData> _data = _load();
  AppRelease? _update;
  /// Main club first: false shows only the club of the login; kept on this phone.
  bool _showAll = false;
  String get _showAllKey => 'avilonx.allClubs.${widget.profile.memberId}';

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted && (p.getBool(_showAllKey) ?? false)) setState(() => _showAll = true);
    });
    newerRelease().then((r) {
      if (mounted && r != null) setState(() => _update = r);
    });
  }

  Future<_DashboardData> _load() async {
    final ids = await Api.myMemberIds(widget.profile);
    final results = await Future.wait([
      widget.profile.memberId == null ? Future.value(null) : Api.member(widget.profile.memberId!),
      Api.openRaces(),
      Api.entries(ids),
    ]);
    final entries = results[2] as List<Map<String, dynamic>>;
    final clocks = await Api.clocks(entries.map((e) => (e['id'] as num).toInt()).toList());
    Map<String, dynamic>? all;
    try {
      all = await Api.racesAll();
    } catch (_) {
      all = null; // older server: the open races list below
    }
    return _DashboardData(results[0] as Map<String, dynamic>?, results[1] as List<Map<String, dynamic>>, entries, clocks, all);
  }

  void _toggleClubs() {
    setState(() => _showAll = !_showAll);
    SharedPreferences.getInstance().then((p) => p.setBool(_showAllKey, _showAll));
  }

  Future<void> _refresh() async {
    final next = _load();
    setState(() {
      _data = next;
    });
    await next;
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: FutureBuilder<_DashboardData>(
        future: _data,
        builder: (context, snap) {
          final children = <Widget>[AvHeader(title: 'My races', club: widget.club)];
          if (snap.connectionState != ConnectionState.done) {
            children.add(const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())));
          } else if (snap.hasError) {
            children.add(Padding(padding: const EdgeInsets.all(18), child: Note(errorText(snap.error!), kind: NoteKind.bad)));
          } else {
            children.add(_body(snap.data!));
          }
          return ListView(padding: EdgeInsets.zero, children: children);
        },
      ),
    );
  }

  Widget _body(_DashboardData d) {
    final name = (d.member?['full_name'] as String? ?? widget.profile.username).split(' ').first;
    // Main club first: counters, reminders and races of the club of the login,
    // until "Show all my clubs".
    final mainClubId = widget.profile.clubId;
    final mainClubName = widget.club ?? 'my club';
    final several = hasOtherClubs(d.races, mainClubId) || hasOtherClubs(List<Map<String, dynamic>>.from(d.all?['races'] as List? ?? const []), mainClubId);
    final showAll = _showAll || !several;
    final races = showAll ? d.races : filterRaces(d.races, mainClubId);
    final mine = races.where((r) => d.entries.any((e) => e['race_id'] == r['id'])).toList();
    final clockedEntryIds = d.clocks.map((c) => c['race_entry_id']).toSet();
    // Show up: clocked, still provisional, in an open race that needs it.
    final waiting = <String>[];
    for (final race in mine) {
      if (race['requires_show_up'] == false) continue;
      final rings = d.entries
          .where((e) => e['race_id'] == race['id'] && d.clocks.any((c) => c['race_entry_id'] == e['id'] && c['verification'] == 'provisional'))
          .map((e) => e['pigeon_ring'] ?? '')
          .join(', ');
      if (rings.isNotEmpty) waiting.add('Bring $rings to the club for Show up before ${race['name']} is closed, or it is disqualified.');
    }
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Welcome, $name', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, fontStyle: FontStyle.italic, letterSpacing: -0.5, color: AvColors.ink)),
        if (d.member != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text('${d.member!['loft_name'] ?? ''} · Member ${d.member!['member_no'] ?? ''}', style: const TextStyle(color: AvColors.muted, fontWeight: FontWeight.w600)),
          ),
        if (_update != null) ...[
          const SizedBox(height: 14),
          Note('AvilonX ${_update!.versionName} is ready. Download it and open it to update; your sign-in stays.'),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => launchUrl(Uri.parse(_update!.apk), mode: LaunchMode.externalApplication),
            icon: const Icon(Icons.system_update),
            label: Text('Update to ${_update!.versionName}'),
          ),
        ],
        const SizedBox(height: 16),
        MainButton(label: 'Clock a pigeon', icon: Icons.arrow_forward, onPressed: widget.onClock),
        const SizedBox(height: 16),
        Row(children: [
          _count('Open race entries', d.entries.where((e) => mine.any((r) => r['id'] == e['race_id'])).length),
          const SizedBox(width: 10),
          _count('Clocking receipts', clockedEntryIds.length),
          const SizedBox(width: 10),
          _count('Open schedules', mine.length),
        ]),
        // Same order as the website: the loft reader under the counters, then the reminders.
        const SizedBox(height: 16),
        const ReaderStatusCard(),
        if (waiting.isNotEmpty) ...[
          const SizedBox(height: 16),
          SectionCard(
            title: 'Reminders',
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, text) in waiting.indexed) Padding(padding: EdgeInsets.only(top: i == 0 ? 0 : 8), child: Note(text, kind: NoteKind.warn)),
            ]),
          ),
        ],
        const SizedBox(height: 16),
        d.all != null
            ? SectionCard(
                title: showAll ? 'My races in all clubs' : 'My races · $mainClubName',
                icon: Icons.emoji_events_outlined,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (several)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(key: const Key('club-toggle'), onPressed: _toggleClubs, child: Text(clubToggleText(showAll, mainClubName))),
                    ),
                  MemberRacesList(data: d.all!, mainClubId: mainClubId, showAll: showAll),
                ]),
              )
            : SectionCard(
          title: 'Open races',
          icon: Icons.emoji_events_outlined,
          child: mine.isEmpty
              ? const Text('No open race with your pigeons right now.', style: TextStyle(color: AvColors.muted))
              : Column(children: [
                  for (final r in mine)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(r['name'] ?? '', style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text('${r['release_location'] ?? ''} · Release ${phDateTime(r['release_at_utc'], seconds: false)}'),
                      trailing: Text('${d.entries.where((e) => e['race_id'] == r['id']).length} birds', style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                ]),
        ),
      ]),
    );
  }

  Widget _count(String label, int value) => Expanded(
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: neoBox(),
          child: Column(children: [
            Text(label, textAlign: TextAlign.center, style: const TextStyle(color: AvColors.ink, fontSize: 13, fontWeight: FontWeight.w800, height: 1.2)),
            const SizedBox(height: 2),
            Text('$value', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, fontStyle: FontStyle.italic, letterSpacing: -0.8, color: AvColors.ink)),
          ]),
        ),
      );
}
