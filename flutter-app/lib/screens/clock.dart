// Clock a pigeon: Sticker (camera box + scratch code + SEND) and Eclock (the
// phone's NFC reads the bird's tag; "Ready to Scan" sheet like the website).
import 'package:material_ui/material_ui.dart';
import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/nfc_manager_android.dart';

import '../api.dart';
import '../club_logic.dart';
import '../format.dart';
import '../offline_queue.dart';
import '../theme.dart';
import '../widgets/race_live.dart';
import '../widgets/common.dart';
import '../widgets/sticker_scan_box.dart';

class ClockScreen extends StatefulWidget {
  const ClockScreen({super.key, required this.profile, this.club, this.races, this.send, this.saveCheck});
  final Profile profile;
  final String? club;

  /// Replaced in tests: the member's open races, sending a code, saving a Check sticker.
  final Future<List<Map<String, dynamic>>> Function()? races;
  final Future<Map<String, dynamic>> Function(String code, int? raceId)? send;
  final Future<Map<String, dynamic>> Function(int logId, int entryId)? saveCheck;

  @override
  State<ClockScreen> createState() => _ClockScreenState();
}

class _ClockScreenState extends State<ClockScreen> {
  bool _eclock = false;
  final _code = TextEditingController();
  bool _sending = false;
  int? _raceId;
  /// My entries (their distance shows on the live race display).
  List<Map<String, dynamic>> _entries = const [];
  /// Check sticker after a code that matched nothing: the bird picked, saving.
  bool _checkOpen = false, _checkSaving = false;
  int? _checkEntry;
  String? _checkNote;
  /// The last sticker sent: the server's answer, shown under SEND.
  Map<String, dynamic>? _last;
  late Future<List<Map<String, dynamic>>> _races = _loadRaces();
  /// Offline clocking: scans kept on this phone, and the last ones sent.
  List<Map<String, dynamic>> _waiting = const [], _sentLately = const [];
  bool _flushing = false;

  @override
  void initState() {
    super.initState();
    _sendWaiting();
  }

  Future<void> _loadQueue() async {
    final waiting = await OfflineQueue.pending(), sent = await OfflineQueue.sent();
    if (mounted) {
      setState(() {
        _waiting = waiting.where((x) => x['user'] == widget.profile.id).toList();
        _sentLately = sent.where((x) => x['user'] == widget.profile.id).take(5).toList();
      });
    }
  }

  /// Send the kept scans now (also done by itself every 30 seconds).
  Future<void> _sendWaiting() async {
    await _loadQueue();
    if (_waiting.isEmpty || _flushing) return;
    setState(() => _flushing = true);
    try {
      await OfflineQueue.flush();
    } finally {
      if (mounted) setState(() => _flushing = false);
      await _loadQueue();
    }
  }

  Future<List<Map<String, dynamic>>> _loadRaces() async {
    final List<Map<String, dynamic>> races;
    if (widget.races != null) {
      races = await widget.races!();
    } else {
      final ids = await Api.myMemberIds(widget.profile);
      final results = await Future.wait([Api.openRaces(), Api.entries(ids)]);
      final entries = results[1];
      _entries = entries;
      races = results[0].where((r) => entries.any((e) => e['race_id'] == r['id'])).toList();
    }
    // Both Race dropdowns start on the club's latest race (as on the website).
    final keep = races.any((r) => r['id'] == _raceId);
    if (!keep && mounted) setState(() => _raceId = (latestRace(races)?['id'] as num?)?.toInt());
    return races;
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _sendSticker() async {
    final code = _code.text.trim();
    if (code.isEmpty) return showMessage(context, 'Type or scan the scratch code.', error: true);
    if (sixDigitCode(code) == null) return showMessage(context, 'The scratch code is 6 digits.', error: true);
    setState(() {
      _sending = true;
      _last = null;
      _resetCheck();
    });
    try {
      final data = await (widget.send ?? (c, race) => Api.clockSticker(c, raceId: race))(code, _raceId);
      if (!mounted) return;
      if (data['status'] == 'accepted' || data['status'] == 'duplicate') _code.clear();
      if (!mounted) return;
      setState(() => _last = data);
    } catch (error) {
      if (error is ApiException && error.isOffline) {
        // No signal: kept with the scan time, sent by itself when the server answers.
        await OfflineQueue.add(kind: 'sticker', value: code, raceId: _raceId, user: widget.profile.id);
        _code.clear();
        if (mounted) setState(() => _last = {'status': 'saved', 'code': code});
        await _loadQueue();
      } else if (mounted) {
        setState(() => _last = {'status': 'rejected', 'message': errorText(error)});
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _resetCheck() {
    _checkOpen = false;
    _checkSaving = false;
    _checkEntry = null;
    _checkNote = null;
  }

  /// Check sticker: save the code that matched nothing for the bird picked.
  Future<void> _saveCheck(Map<String, dynamic> offer) async {
    final entry = _checkEntry;
    if (entry == null) return;
    setState(() {
      _checkSaving = true;
      _checkNote = null;
    });
    try {
      final data = await (widget.saveCheck ?? Api.saveCheckSticker)((offer['log_id'] as num).toInt(), entry);
      if (!mounted) return;
      if (data['status'] != 'accepted') {
        setState(() => _checkNote = '${data['message'] ?? 'Could not save it.'}');
      } else {
        _code.clear();
        setState(() {
          _last = data;
          _resetCheck();
        });
      }
    } catch (error) {
      if (mounted) setState(() => _checkNote = errorText(error));
    } finally {
      if (mounted) setState(() => _checkSaving = false);
    }
  }

  /// The camera read a code: filled in, the member checks it and presses SEND.
  void _codeRead(String value) => setState(() {
        _code.text = value;
        _last = null;
        _resetCheck();
      });

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async {
        final next = _loadRaces();
        setState(() {
          _races = next;
        });
        await next;
      },
      child: ListView(padding: EdgeInsets.zero, children: [
        AvHeader(title: 'Clock a pigeon', club: widget.club, pigeon: 'pigeon-curious'),
        Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Record your pigeon', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AvColors.ink)),
            const Text('Choose a way to clock your pigeon in the current race.', style: TextStyle(color: AvColors.muted)),
            const SizedBox(height: 14),
            _tabs(),
            const SizedBox(height: 14),
            _eclock ? _eclockCard() : _stickerCard(),
            if (_waiting.isNotEmpty || _sentLately.isNotEmpty) ...[const SizedBox(height: 14), _queueCard()],
          ]),
        ),
      ]),
    );
  }

  Widget _tabs() {
    Widget tab(String label, IconData icon, bool on, VoidCallback tap) => Expanded(
          child: Semantics(
            selected: on,
            button: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: tap,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                height: 40,
                decoration: BoxDecoration(
                  color: on ? AvColors.paper : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                  boxShadow: on ? const [BoxShadow(color: Color(0x1F000000), blurRadius: 8, offset: Offset(0, 3))] : null,
                ),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(icon, color: on ? AvColors.blue : AvColors.muted, size: 20),
                  const SizedBox(width: 6),
                  Text(label, style: TextStyle(color: AvColors.ink, fontWeight: on ? FontWeight.w600 : FontWeight.w400, fontSize: 15, letterSpacing: -0.2)),
                ]),
              ),
            ),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(color: AvColors.fill, borderRadius: BorderRadius.circular(11)),
      child: Row(children: [
        tab('Sticker', Icons.qr_code_2, !_eclock, () => setState(() => _eclock = false)),
        tab('Eclock', Icons.contactless_outlined, _eclock, () => setState(() => _eclock = true)),
      ]),
    );
  }

  Widget _openRaces() => FutureBuilder<List<Map<String, dynamic>>>(
        future: _races,
        builder: (context, snap) {
          final races = snap.data ?? const [];
          final text = snap.connectionState != ConnectionState.done
              ? 'Checking your open races…'
              : races.isEmpty
                  ? 'No race of yours is open right now.'
                  : 'Starts on your club\'s latest race. With “Any open race”, the race is found from the sticker.';
          return Text(text, style: const TextStyle(color: AvColors.muted));
        },
      );

  Widget _stickerCard() => SectionCard(
        title: 'Clock with sticker scratch code',
        icon: Icons.qr_code_2,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // Same as the website: the live race inside the camera box, then the
          // scratch code and SEND, then the race picker.
          _scanWithRace(),
          const SizedBox(height: 16),
          const Text('Scratch code', style: TextStyle(fontWeight: FontWeight.w700)),
          CodeSendRow(
            controller: _code,
            onSend: _sendSticker,
            busy: _sending,
            fieldKey: const Key('sticker-code'),
            sixDigits: true,
            hint: '6-digit scratch code',
            sendKey: const Key('sticker-send'),
            onChanged: (_) => _last == null
                ? null
                : setState(() {
                    _last = null;
                    _resetCheck();
                  }),
          ),
          if (_last != null) ...[const SizedBox(height: 14), _stickerResult(_last!), ..._checkOffer(_last!)],
          const SizedBox(height: 14),
          _raceDropdown(const Key('sticker-race')),
          const SizedBox(height: 12),
          _openRaces(),
        ]),
      );

  /// Under SEND: clocked (green), already clocked (blue) or not clocked (red).
  Widget _stickerResult(Map<String, dynamic> d) {
    final status = '${d['status']}';
    if (status == 'saved') return savedOfflineCard(const Key('sticker-result'), 'Sticker ${d['code']}');
    final ok = status == 'accepted', again = status == 'duplicate';
    if (ok && d['check_sticker'] == true) {
      return ScanResultCard(
        key: const Key('sticker-result'),
        status: status,
        title: 'Clocked – Check sticker in ${d['race'] ?? 'the race'}${d['club_name'] != null ? ' (${d['club_name']})' : ''}',
        detail: [
          if (d['pigeon_ring'] != null) 'Ring ${d['pigeon_ring']}',
          if (d['received_at_utc'] != null) phDateTime(d['received_at_utc']),
          'code sent ${d['code'] ?? ''}',
          'the club checks the sticker',
        ].join(' · '),
        onReceipt: () => showReceipt(context, d),
      );
    }
    return ScanResultCard(
      key: const Key('sticker-result'),
      status: status,
      title: ok ? 'Clocked in ${d['race'] ?? 'the race'}${d['club_name'] != null ? ' (${d['club_name']})' : ''}' : again ? 'Already clocked' : 'Not clocked',
      detail: ok || again
          ? [if (d['pigeon_ring'] != null) 'Ring ${d['pigeon_ring']}', if (d['received_at_utc'] != null) phDateTime(d['received_at_utc']), if (ok) 'provisional until the club verifies it'].join(' · ')
          : '${d['message'] ?? 'This code could not be clocked.'}',
      onReceipt: ok || again ? () => showReceipt(context, d) : null,
      more: scanMoreLines(d),
    );
  }

  /// The camera box with the live race over it (no race: the plain box).
  Widget _scanWithRace() => FutureBuilder<List<Map<String, dynamic>>>(
        future: _races,
        builder: (context, snap) {
          final races = snap.data ?? const <Map<String, dynamic>>[];
          final race = races.where((r) => r['id'] == _raceId).firstOrNull ?? latestRace(races);
          final mine = race == null ? null : _entries.where((e) => e['race_id'] == race['id'] && ((e['distance_m'] as num?) ?? 0) > 0).firstOrNull;
          return StickerScanBox(
            onCode: _codeRead,
            accept: sixDigitCode,
            frameOnly: true,
            skippedHint: 'Only the 6-digit scratch code is read. Aim the frame at it.',
            overlay: race == null
                ? null
                : RaceLive(race: {
                    ...race,
                    // "Cat Race · Mayma Club", as the website.
                    if (widget.club != null && (race['club_id'] as num?)?.toInt() == widget.profile.clubId) 'name': '${race['name']} · ${widget.club}',
                    'distance_m': mine?['distance_m'] ?? race['distance_m'],
                  }, camera: true),
          );
        },
      );

  /// The live race display: the race picked, or with "Any open race" my latest one; my entry's distance.
  Widget _raceLive() => FutureBuilder<List<Map<String, dynamic>>>(
        future: _races,
        builder: (context, snap) {
          final races = snap.data ?? const <Map<String, dynamic>>[];
          final race = races.where((r) => r['id'] == _raceId).firstOrNull ?? latestRace(races);
          if (race == null) return const SizedBox.shrink();
          final mine = _entries.where((e) => e['race_id'] == race['id'] && ((e['distance_m'] as num?) ?? 0) > 0).firstOrNull;
          return Padding(padding: const EdgeInsets.only(bottom: 14), child: RaceLive(race: {...race, 'distance_m': mine?['distance_m'] ?? race['distance_m']}));
        },
      );

  /// The Race dropdown (Sticker and Eclock tabs): "Any open race" or one race.
  Widget _raceDropdown(Key key) => FutureBuilder<List<Map<String, dynamic>>>(
        future: _races,
        builder: (context, snap) => DropdownButtonFormField<int?>(
          key: ValueKey('$key-$_raceId-${snap.data?.length ?? -1}'),
          initialValue: _raceId,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Race', prefixIcon: Icon(Icons.emoji_events_outlined)),
          items: [
            const DropdownMenuItem<int?>(value: null, child: Text("Any open race I'm entered in")),
            for (final r in snap.data ?? const <Map<String, dynamic>>[])
              DropdownMenuItem<int?>(value: (r['id'] as num).toInt(), child: Text('${r['name']} · ${r['release_location'] ?? ''}', overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (v) => setState(() => _raceId = v),
        ),
      );

  /// After a code that matched nothing: "Clock anyway – Check sticker" for one of
  /// the member's birds (the server lists them; none: no offer).
  List<Widget> _checkOffer(Map<String, dynamic> d) {
    final offer = d['check_sticker'];
    if (d['status'] == 'accepted' || d['status'] == 'duplicate' || offer is! Map) return const [];
    final birds = [for (final b in (offer['birds'] as List? ?? const [])) Map<String, dynamic>.from(b as Map)];
    if (birds.isEmpty) return const [];
    String label(Map<String, dynamic> b) => '${b['pigeon_ring'] ?? 'Bird'} · ${b['race']}${b['club_name'] != null ? ' (${b['club_name']})' : ''}';
    return [
      const SizedBox(height: 10),
      Container(
        key: const Key('check-offer'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: AvColors.warnBg, borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Sure the code is right? Save this clocking for one of your birds: the time you sent the code is kept and the club checks the sticker. Each bird can be saved once per race.',
              style: TextStyle(color: AvColors.ink)),
          const SizedBox(height: 10),
          if (!_checkOpen)
            OutlinedButton(
              key: const Key('check-open'),
              onPressed: () => setState(() {
                _checkOpen = true;
                _checkEntry = (birds.first['entry_id'] as num).toInt();
              }),
              child: const Text('Clock anyway – Check sticker'),
            )
          else ...[
            DropdownButtonFormField<int>(
              key: const Key('check-bird'),
              initialValue: _checkEntry,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Bird'),
              items: [for (final b in birds) DropdownMenuItem(value: (b['entry_id'] as num).toInt(), child: Text(label(b), overflow: TextOverflow.ellipsis))],
              onChanged: (v) => setState(() => _checkEntry = v),
            ),
            const SizedBox(height: 10),
            FilledButton(
              key: const Key('check-save'),
              onPressed: _checkSaving ? null : () => _saveCheck(Map<String, dynamic>.from(offer)),
              child: Text(_checkSaving ? 'Saving…' : 'Save with Check sticker'),
            ),
            const SizedBox(height: 6),
            Text(_checkNote ?? 'Within ${offer['minutes'] ?? 15} minutes of sending the code.',
                key: const Key('check-note'), style: TextStyle(fontSize: 12.5, color: _checkNote != null ? AvColors.bad : AvColors.muted)),
          ],
        ]),
      ),
    ];
  }

  /// Offline clocking: what waits on this phone, and what was sent from it lately.
  Widget _queueCard() => SectionCard(
        key: const Key('offline-queue'),
        title: _waiting.isEmpty ? 'Sent from this phone' : 'Waiting to send (${_waiting.length})',
        icon: _waiting.isEmpty ? Icons.cloud_done_outlined : Icons.cloud_upload_outlined,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (_waiting.isNotEmpty) ...[
            const Note('Scanned with no signal. The scan time is kept and each one is sent by itself as soon as the phone is online. Keep the app signed in.'),
            const SizedBox(height: 8),
            for (final x in _waiting)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Text('${x['kind'] == 'nfc' ? 'Tag ${formatNfcUid('${x['value']}')}' : 'Sticker ${x['value']}'} · scanned ${phDateTime(x['scanned_at'])}',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('offline-send'),
              onPressed: _flushing ? null : _sendWaiting,
              icon: const Icon(Icons.send),
              label: Text(_flushing ? 'Sending…' : 'Send now'),
            ),
          ],
          if (_sentLately.isNotEmpty) ...[
            if (_waiting.isNotEmpty) const SizedBox(height: 12),
            const Text('Sent lately', style: TextStyle(fontWeight: FontWeight.w700)),
            for (final x in _sentLately)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Text(OfflineQueue.describe(x),
                    style: TextStyle(color: x['status'] == 'accepted' ? AvColors.ok : x['status'] == 'duplicate' ? AvColors.blueDeep : AvColors.bad)),
              ),
          ],
        ]),
      );

  Widget _eclockCard() => SectionCard(
        title: 'Clock with NFC tag',
        subtitle: "Use your phone's NFC to scan the pigeon's tag and record its arrival.",
        icon: Icons.contactless_outlined,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Note('Press Start scanning, then hold each arriving pigeon\'s tag against the back of this phone. Each tap is sent straight away.'),
          const SizedBox(height: 14),
          _raceDropdown(const Key('nfc-race')),
          const SizedBox(height: 14),
          _raceLive(),
          MainButton(label: 'Start scanning', icon: Icons.contactless, onPressed: () => showScanSheet(context, raceId: _raceId, offlineUser: widget.profile.id).then((_) => _loadQueue())),
        ]),
      );
}

/// The receipt after a clocking (same details as the website's).
Future<void> showReceipt(BuildContext context, Map<String, dynamic> d) => showDialog(
      context: context,
      builder: (context) {
        final accepted = d['status'] == 'accepted';
        final rows = <(String, String)>[
          ('Race', '${d['race'] ?? '—'}'),
          if (d['club_name'] != null) ('Club', '${d['club_name']}'),
          ('Pigeon ring', '${d['pigeon_ring'] ?? '—'}'),
          ('Release point', '${d['release_location'] ?? '—'}'),
          ('Arrival time', phDateTime(d['received_at_utc'])),
          if (d['check_sticker'] == true) ('Code sent', '${d['code'] ?? '—'} (Check sticker)'),
          ('Flying time', flightTime(d['flight_seconds'])),
          ('Distance', km(d['distance_m'])),
          ('Speed', d['speed_m_per_min'] == null ? '—' : '${speed(d['speed_m_per_min'])} m/min'),
        ];
        return AlertDialog(
          title: Text(d['check_sticker'] == true ? 'Clocked – Check sticker' : accepted ? 'Pigeon clocked' : 'Already clocked'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(d['check_sticker'] == true ? 'Saved at the time you sent the code. The club checks the sticker, then accepts it.' : accepted ? 'Provisional until verified by the club.' : 'This pigeon already had a receipt; here are its details.', style: const TextStyle(color: AvColors.muted, fontSize: 13)),
            const SizedBox(height: 10),
            for (final (label, value) in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  Expanded(child: Text(label, style: const TextStyle(color: AvColors.muted))),
                  Flexible(child: Text(value, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700))),
                ]),
              ),
          ]),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
        );
      },
    );

/// "Ready to Scan": the phone's NFC reads each tag and clocks the bird.
Future<void> showScanSheet(BuildContext context,
        {int? raceId, Future<Map<String, dynamic>> Function(String uid, int? raceId)? clock, bool showUp = false, String? offlineUser}) =>
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ScanSheet(raceId: raceId, clock: clock, showUp: showUp, offlineUser: offlineUser),
    );

/// A scan kept on the phone with no signal (sent by itself later).
Widget savedOfflineCard(Key key, String what) => Container(
      key: key,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(color: AvColors.warnBg, borderRadius: BorderRadius.circular(14)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.cloud_off, color: AvColors.ink),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Saved on this phone – no signal', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: AvColors.ink)),
            const SizedBox(height: 2),
            Text('$what: the scan time is kept. It is sent by itself as soon as the phone is online, and marked Offline in the results.',
                style: const TextStyle(color: AvColors.ink)),
          ]),
        ),
      ]),
    );

enum ScanState { ready, done, error }

class ScanSheet extends StatefulWidget {
  const ScanSheet({super.key, this.raceId, this.clock, this.useNfc = true, this.showUp = false, this.offlineUser});
  /// The member's account: a tag read with no signal is kept on the phone for it.
  final String? offlineUser;
  /// Show up at the club: "Verified" instead of "Clocked".
  final bool showUp;
  final int? raceId;

  /// false in tests: no NFC session, tags come through [ScanSheetState.onTag].
  final bool useNfc;

  /// Sends a tag; replaced in tests.
  final Future<Map<String, dynamic>> Function(String uid, int? raceId)? clock;

  @override
  State<ScanSheet> createState() => ScanSheetState();
}

class ScanSheetState extends State<ScanSheet> {
  ScanState state = ScanState.ready;
  String title = 'Ready to Scan', text = "Hold your phone near the pigeon's tag.", detail = '';
  bool _session = false, _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.useNfc) _start();
  }

  @override
  void dispose() {
    if (_session) NfcManager.instance.stopSession();
    super.dispose();
  }

  Future<void> _start() async {
    try {
      final available = await NfcManager.instance.checkAvailability();
      if (available != NfcAvailability.enabled) {
        _show(ScanState.error, 'NFC is off', available == NfcAvailability.disabled
            ? 'Turn on NFC in the phone settings, then try again.'
            : 'This phone cannot read NFC tags. Use the Sticker tab instead.');
        return;
      }
      await NfcManager.instance.startSession(
        pollingOptions: {NfcPollingOption.iso14443, NfcPollingOption.iso15693},
        onDiscovered: (tag) async {
          final id = NfcTagAndroid.from(tag)?.id;
          if (id == null) return _show(ScanState.error, 'Could not read the tag', 'Hold it still against the back of the phone.');
          await onTag(uidFromBytes(id));
        },
      );
      _session = true;
    } catch (error) {
      _show(ScanState.error, 'NFC is not ready', errorText(error));
    }
  }

  /// A tag was read: clock the bird and show the result.
  Future<void> onTag(String raw) async {
    if (_busy || state != ScanState.ready) return;
    final uid = normalizeNfcUid(raw);
    if (uid == null || uid.isEmpty) return _show(ScanState.error, 'Not clocked', 'That is not a valid tag ID.');
    _busy = true;
    try {
      final d = await (widget.clock ?? (u, r) => Api.clockTag(u, raceId: r))(uid, widget.raceId);
      final status = d['status'];
      if (status == 'accepted' || status == 'duplicate') {
        _show(ScanState.done, widget.showUp ? (status == 'accepted' ? 'Verified' : 'Already verified') : status == 'accepted' ? 'Scan Complete' : 'Already clocked',
            '${d['pigeon_ring'] ?? formatNfcUid(uid)} ${widget.showUp ? (status == 'accepted' ? 'showed up' : 'was already verified') : status == 'accepted' ? 'clocked' : 'already has a receipt'}',
            '${phDateTime(d['received_at_utc'])} · ${d['race'] ?? ''}');
      } else {
        _show(ScanState.error, 'Not clocked', (d['message'] ?? 'This tag could not be clocked.').toString(), 'Tag ${formatNfcUid(uid)}');
      }
    } catch (error) {
      if (error is ApiException && error.isOffline && widget.offlineUser != null) {
        await OfflineQueue.add(kind: 'nfc', value: uid, raceId: widget.raceId, user: widget.offlineUser!);
        _show(ScanState.done, 'Saved offline', 'No signal: the scan time is kept and it is sent by itself when the phone is online.', 'Tag ${formatNfcUid(uid)}');
        return;
      }
      _show(ScanState.error, 'Not clocked', errorText(error), 'Tag ${formatNfcUid(uid)}');
    } finally {
      _busy = false;
    }
  }

  void _show(ScanState s, String t, String x, [String d = '']) {
    if (!mounted) return;
    setState(() {
      state = s;
      title = t;
      text = x;
      detail = d;
    });
  }

  void _next() => _show(ScanState.ready, 'Ready to Scan', "Hold your phone near the pigeon's tag.");

  @override
  Widget build(BuildContext context) {
    final (color, icon) = switch (state) {
      ScanState.ready => (const Color(0xFF8E8E93), Icons.smartphone_outlined),
      ScanState.done => (const Color(0xFF0A84FF), Icons.check_rounded),
      ScanState.error => (const Color(0xFFFF3B30), Icons.close_rounded),
    };
    Widget button(String label, VoidCallback onTap, {bool main = false}) => SizedBox(
          height: 54,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: main ? const Color(0xFF0A84FF) : const Color(0xFFD1D1D6),
              foregroundColor: main ? Colors.white : Colors.black,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              textStyle: const TextStyle(fontFamily: fontFamily, fontSize: 18, fontWeight: FontWeight.w700),
            ),
            onPressed: onTap,
            child: Text(label),
          ),
        );
    return SafeArea(
      child: Container(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(30)),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 28, color: Color(0xFF8E8E93), fontWeight: FontWeight.w500)),
          const SizedBox(height: 18),
          Center(
            child: Container(
              width: 124,
              height: 124,
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: color, width: 3)),
              child: Icon(icon, size: state == ScanState.ready ? 70 : 64, color: color),
            ),
          ),
          const SizedBox(height: 18),
          Text(text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, color: Colors.black)),
          if (detail.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(detail, textAlign: TextAlign.center, style: const TextStyle(color: AvColors.muted))),
          const SizedBox(height: 24),
          if (state == ScanState.ready)
            button('Cancel', () => Navigator.pop(context))
          else ...[
            button('Scan next', _next, main: true),
            const SizedBox(height: 10),
            button('Done', () => Navigator.pop(context)),
          ],
        ]),
      ),
    );
  }
}
