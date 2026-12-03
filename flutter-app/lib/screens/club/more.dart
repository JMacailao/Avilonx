// Club → More: Race entries, Show up, Bird bonding, Race points, Results, My
// coordinates; administrators also Billing, Club settings and Entry remarks;
// fingerprint sign-in, the website and sign out.
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../api.dart';
import '../../config.dart';
import '../../theme.dart';
import '../../widgets/biometric_switch.dart';
import '../../widgets/common.dart';
import '../my_coordinates.dart';
import '../results.dart';
import 'billing.dart';
import 'birds.dart';
import 'club_settings.dart';
import 'entries.dart';
import 'points.dart';
import 'remarks.dart';
import 'results_admin.dart';
import 'showup.dart';

class ClubMoreScreen extends StatelessWidget {
  const ClubMoreScreen({super.key, required this.profile, this.club, required this.onSignedOut});
  final Profile profile;
  final String? club;
  final VoidCallback onSignedOut;

  Widget _link(BuildContext context, String key, IconData icon, String title, String subtitle, Widget Function() page) => ListTile(
        key: Key(key),
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon, color: AvColors.blue),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page())),
      );

  void _open(String path) => launchUrl(Uri.parse('$websiteUrl/$path'), mode: LaunchMode.externalApplication);

  @override
  Widget build(BuildContext context) => ListView(padding: EdgeInsets.zero, children: [
        AvHeader(title: 'More', club: club, pigeon: 'pigeon-side'),
        Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SectionCard(
              title: 'Signed in as ${profile.username}',
              subtitle: profile.isAdmin ? 'Club administrator' : 'Club staff',
              icon: Icons.badge_outlined,
              child: BiometricSwitch(username: profile.username),
            ),
            const SizedBox(height: 12),
            SectionCard(
              title: 'Club',
              icon: Icons.apps,
              child: Column(children: [
                ListTile(
                  key: const Key('club-scan-sheet'),
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.document_scanner_outlined, color: AvColors.blue),
                  title: const Text('Scan race sheet', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Photograph the loading form: opens in the browser, already signed in'),
                  trailing: const Icon(Icons.open_in_new),
                  onTap: () async {
                    try {
                      final url = await Api.loginLink('pages/admin/entries/index.html?tab=sheet');
                      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
                    } catch (error) {
                      if (context.mounted) showMessage(context, errorText(error), error: true);
                    }
                  },
                ),
                const Divider(),
                _link(context, 'club-entries', Icons.playlist_add_check, 'Race entries', 'Enter birds in a race, remove entries', () => EntriesScreen(club: club)),
                const Divider(),
                _link(context, 'club-showup', Icons.verified_outlined, 'Show up', 'Verify clocked birds at the club with their tag', () => Scaffold(body: ShowUpScreen(club: club))),
                const Divider(),
                _link(context, 'club-birds', Icons.flutter_dash, 'Bird bonding', 'Ring, photo and RFID tag of each bird', () => BirdsScreen(club: club, clubId: profile.clubId)),
                const Divider(),
                _link(context, 'club-points', Icons.place_outlined, 'Race points', 'Release points and their coordinates', () => PointsScreen(club: club)),
                const Divider(),
                _link(context, 'club-race-results', Icons.leaderboard_outlined, 'Results', 'Ranking of each race of the club', () => Scaffold(body: ClubResultsScreen(club: club))),
                const Divider(),
                _link(context, 'club-coordinates', Icons.my_location, 'My coordinates', 'Your exact spot from the phone GPS', () => Scaffold(body: MyCoordinatesScreen(club: club))),
              ]),
            ),
            if (profile.isAdmin) ...[
              const SizedBox(height: 12),
              SectionCard(
                title: 'Administrator',
                icon: Icons.admin_panel_settings_outlined,
                child: Column(children: [
                  _link(context, 'club-billing', Icons.account_balance_wallet_outlined, 'Billing', 'Credits, buy credits, credit history', () => BillingScreen(club: club)),
                  const Divider(),
                  _link(context, 'club-settings', Icons.settings_outlined, 'Club settings', 'Sticker rule, devices, clocking by chat', () => Scaffold(body: ClubSettingsScreen(profile: profile, club: club))),
                  const Divider(),
                  _link(context, 'club-remarks', Icons.label_outline, 'Entry remarks', 'Remarks ticked on race entries', () => Scaffold(body: RemarksScreen(club: club))),
                ]),
              ),
            ],
            const SizedBox(height: 12),
            SectionCard(
              child: Column(children: [
                ListTile(
                  key: const Key('club-results'),
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.trending_up, color: AvColors.blue),
                  title: const Text('Race results', style: TextStyle(fontWeight: FontWeight.w700)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => Scaffold(body: ResultsScreen(club: club, clubId: profile.clubId)))),
                ),
                const Divider(),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.open_in_new, color: AvColors.blue),
                  title: const Text('Open the website', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Excel imports, printing and the other club tools'),
                  onTap: () => _open('pages/login/index.html'),
                ),
              ]),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: AvColors.bad),
              onPressed: () async {
                await Api.signOut();
                onSignedOut();
              },
              icon: const Icon(Icons.logout),
              label: const Text('Sign out'),
            ),
          ]),
        ),
      ]);
}
