// Club → More: every club screen as big tiles in groups (Race day, Members &
// birds, Places, Club; administrator-only tiles hidden for staff), then the
// account (fingerprint, reset email), the website and sign out.
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../api.dart';
import '../../config.dart';
import '../../theme.dart';
import '../../widgets/biometric_switch.dart';
import '../../widgets/common.dart';
import '../../widgets/email_card.dart';
import '../../widgets/menu_grid.dart';
import '../my_coordinates.dart';
import '../results.dart';
import 'billing.dart';
import 'birds.dart';
import 'change_history.dart';
import 'check_sticker.dart';
import 'club_settings.dart';
import 'entries.dart';
import 'join_requests.dart';
import 'overall.dart';
import 'points.dart';
import 'readers.dart';
import 'remarks.dart';
import 'results_admin.dart';
import 'shared_entries.dart';
import 'showup.dart';
import 'team.dart';

class ClubMoreScreen extends StatefulWidget {
  const ClubMoreScreen({super.key, required this.profile, this.club, required this.onSignedOut});
  final Profile profile;
  final String? club;
  final VoidCallback onSignedOut;

  @override
  State<ClubMoreScreen> createState() => _ClubMoreScreenState();
}

class _ClubMoreScreenState extends State<ClubMoreScreen> {
  int _waiting = 0, _checks = 0, _shares = 0;

  @override
  void initState() {
    super.initState();
    _countRequests();
  }

  /// Member requests waiting: a number on their tile (administrators).
  Future<void> _countRequests() async {
    try {
      final n = await Api.checkStickerWaiting();
      if (mounted) setState(() => _checks = n);
    } catch (_) {/* older server: no Check sticker */}
    try {
      final n = await Api.sharesWaiting();
      if (mounted) setState(() => _shares = n);
    } catch (_) {/* older server: no shared entries */}
    if (!widget.profile.isAdmin) return;
    try {
      final n = ((await Api.joinRequests())['requests'] as List? ?? const []).length;
      if (mounted) setState(() => _waiting = n);
    } catch (_) {/* older server: no requests */}
  }

  Future<void> _scanSheet() async {
    try {
      final url = await Api.loginLink('pages/admin/entries/index.html?tab=sheet');
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (error) {
      if (mounted) showMessage(context, errorText(error), error: true);
    }
  }

  Future<void> _open(String key) async {
    final p = widget.profile, club = widget.club;
    if (key == 'club-scan-sheet') return _scanSheet();
    final Widget page = switch (key) {
      'club-entries' => EntriesScreen(club: club),
      'club-showup' => Scaffold(body: ShowUpScreen(club: club)),
      'club-check-sticker' => CheckStickerScreen(club: club, admin: p.isAdmin),
      'club-shared-entries' => SharedEntriesScreen(club: club, admin: p.isAdmin),
      'club-race-results' => Scaffold(body: ClubResultsScreen(club: club)),
      'club-join-requests' => JoinRequestsScreen(club: club),
      'club-birds' => BirdsScreen(club: club, clubId: p.clubId),
      'club-readers' => ReadersScreen(club: club),
      'club-points' => PointsScreen(club: club),
      'club-coordinates' => Scaffold(body: MyCoordinatesScreen(club: club)),
      'club-history' => ChangeHistoryScreen(club: club),
      'club-overall' => OverallResultsScreen(club: club),
      'club-team' => TeamScreen(profile: p, club: club),
      'club-billing' => BillingScreen(club: club),
      'club-settings' => Scaffold(body: ClubSettingsScreen(profile: p, club: club)),
      'club-remarks' => Scaffold(body: RemarksScreen(club: club)),
      _ => Scaffold(body: ResultsScreen(club: club, clubId: p.clubId)), // club-results
    };
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    if (key == 'club-join-requests' || key == 'club-check-sticker' || key == 'club-shared-entries') _countRequests();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.profile;
    return RefreshIndicator(
      onRefresh: _countRequests,
      child: ListView(padding: EdgeInsets.zero, children: [
        AvHeader(title: 'More', club: widget.club, pigeon: 'pigeon-side'),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (_waiting > 0) ...[
              const SizedBox(height: 12),
              Material(
                color: AvColors.warnBg,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: neoBorder),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  key: const Key('club-requests-banner'),
                  leading: const Icon(Icons.person_add_alt_1, color: AvColors.warn),
                  title: Text('$_waiting member request${_waiting == 1 ? '' : 's'} waiting', style: const TextStyle(fontWeight: FontWeight.w800, color: AvColors.warn)),
                  trailing: const Icon(Icons.chevron_right, color: AvColors.warn),
                  onTap: () => _open('club-join-requests'),
                ),
              ),
            ],
            MenuGrid(groups: menuFor(clubMenu, admin: p.isAdmin), badges: {'club-join-requests': _waiting, 'club-check-sticker': _checks, 'club-shared-entries': _shares}, onOpen: _open),
            const SizedBox(height: 18),
            SectionCard(
              title: 'Signed in as ${p.username}',
              subtitle: p.isAdmin ? 'Club administrator' : 'Club staff',
              icon: Icons.badge_outlined,
              child: BiometricSwitch(username: p.username),
            ),
            const SizedBox(height: 12),
            const EmailCard(),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => launchUrl(Uri.parse('$websiteUrl/pages/login/index.html'), mode: LaunchMode.externalApplication),
              icon: const Icon(Icons.open_in_new),
              label: const Text('Open the website (Excel import, printing)'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: AvColors.bad),
              onPressed: () async {
                await Api.signOut();
                widget.onSignedOut();
              },
              icon: const Icon(Icons.logout),
              label: const Text('Sign out'),
            ),
          ]),
        ),
      ]),
    );
  }
}
