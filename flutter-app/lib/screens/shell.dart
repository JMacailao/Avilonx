// The member app: five screens with a bottom bar, like the website on phones.
// More holds My birds, My coordinates, Join a club and the settings.
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../widgets/neo_nav.dart';
import 'clock.dart';
import 'dashboard.dart';
import 'history.dart';
import 'results.dart';
import 'settings.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.profile, this.clubName, required this.onSignedOut});
  final Profile profile;
  final String? clubName;
  final VoidCallback onSignedOut;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final p = widget.profile, club = widget.clubName;
    final screens = [
      DashboardScreen(profile: p, club: club, onClock: () => setState(() => _tab = 2)),
      HistoryScreen(profile: p, club: club),
      ClockScreen(profile: p, club: club),
      ResultsScreen(club: club, clubId: p.clubId),
      SettingsScreen(profile: p, club: club, onSignedOut: widget.onSignedOut),
    ];
    return Scaffold(
      body: IndexedStack(index: _tab, children: screens),
      // Same order as the website, with Clocking in the middle.
      bottomNavigationBar: NeoNavBar(
        selected: _tab,
        center: 2,
        onSelect: (i) => setState(() => _tab = i),
        items: const [
          NeoNavItem(CupertinoIcons.house, 'My races', selectedIcon: CupertinoIcons.house_fill),
          NeoNavItem(CupertinoIcons.clock, 'History', selectedIcon: CupertinoIcons.clock_fill),
          NeoNavItem(CupertinoIcons.dot_radiowaves_left_right, 'Clocking'),
          NeoNavItem(CupertinoIcons.chart_bar, 'Results', selectedIcon: CupertinoIcons.chart_bar_fill),
          NeoNavItem(CupertinoIcons.ellipsis_circle, 'More', selectedIcon: CupertinoIcons.ellipsis_circle_fill),
        ],
      ),
    );
  }
}
