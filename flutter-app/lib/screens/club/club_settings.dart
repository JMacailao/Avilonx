// Club → Club settings (club administrator): sticker rule for RFID entries,
// one device per account, clocking by chat, clocking with no signal.
import 'package:material_ui/material_ui.dart';

import '../../api.dart';
import '../../widgets/common.dart';

class ClubSettingsScreen extends StatefulWidget {
  const ClubSettingsScreen({super.key, required this.profile, this.club});
  final Profile profile;
  final String? club;

  @override
  State<ClubSettingsScreen> createState() => _ClubSettingsScreenState();
}

class _ClubSettingsScreenState extends State<ClubSettingsScreen> {
  Map<String, dynamic>? _club;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final c = await Api.myClub(widget.profile.clubId);
      if (mounted) setState(() => _club = c);
    } catch (error) {
      if (mounted) setState(() => _error = errorText(error));
    }
  }

  Future<void> _run(Future<void> Function() change, String done) async {
    try {
      await change();
      if (mounted) showMessage(context, done);
    } catch (error) {
      if (mounted) showMessage(context, errorText(error), error: true);
    }
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = _club;
    return ListView(padding: EdgeInsets.zero, children: [
      AvHeader(title: 'Club settings', club: widget.club, pigeon: 'pigeon-side'),
      Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (_error != null) Note(_error!, kind: NoteKind.bad),
          if (c == null && _error == null) const Center(child: CircularProgressIndicator()),
          if (c != null) ...[
            SectionCard(
              title: 'Sticker for RFID entries',
              icon: Icons.qr_code_2,
              child: SegmentedButton<String>(
                segments: const [ButtonSegment(value: 'required', label: Text('Required')), ButtonSegment(value: 'optional', label: Text('Optional'))],
                selected: {'${c['rfid_entry_sticker'] ?? 'required'}'},
                onSelectionChanged: (s) => _run(() => Api.setStickerRule(s.first), 'Saved: sticker ${s.first} for RFID entries.'),
              ),
            ),
            const SizedBox(height: 12),
            SectionCard(
              title: 'Accounts',
              icon: Icons.devices_outlined,
              child: Column(children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('One device per account'),
                  subtitle: const Text('Each account can be signed in on one device at a time'),
                  value: c['single_device'] == true || c['single_device'] == 1,
                  onChanged: (v) => _run(() => Api.setSingleDevice(v), v ? 'One device per account is on.' : 'Any number of devices.'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Clocking by chat'),
                  subtitle: const Text('Members may clock by sending the scratch code to the Telegram bot'),
                  value: c['chat_clocking'] != false && c['chat_clocking'] != 0,
                  onChanged: (v) => _run(() => Api.setChatClocking(v), v ? 'Clocking by chat allowed.' : 'Clocking by chat not allowed.'),
                ),
              ]),
            ),
            if (c.containsKey('allow_offline_clock')) ...[
              const SizedBox(height: 12),
              SectionCard(
                title: 'Clocking with no signal',
                icon: Icons.cloud_off_outlined,
                child: SwitchListTile(
                  key: const Key('offline-clock'),
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Use the scan time'),
                  subtitle: const Text('With no signal, the app or website keeps the scan and sends it when online. On: the scan time is the arrival (up to 24 hours later, never before the release; shown with an Offline tag). Off: the time AvilonX receives it.'),
                  value: c['allow_offline_clock'] != false && c['allow_offline_clock'] != 0,
                  onChanged: (v) => _run(() => Api.setOfflineClock(v), v ? 'The scan time is used for scans sent later.' : 'The time received is used for scans sent later.'),
                ),
              ),
            ],
            const SizedBox(height: 12),
            const Note('Club logo and loading form boxes are on the website (Club settings).'),
          ],
        ]),
      ),
    ]);
  }
}
