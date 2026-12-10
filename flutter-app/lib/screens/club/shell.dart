// The club screens for administrators and staff: Race day, Clocking, Members,
// Races and More (race entries, Show up, bird bonding, race points, results, my
// coordinates; administrators also billing, club settings and entry remarks).
import 'package:material_ui/material_ui.dart';

import '../../api.dart';
import '../../widgets/common.dart';
import 'clock.dart';
import 'members.dart';
import 'more.dart';
import 'race_day.dart';
import 'races.dart';

class ClubShell extends StatefulWidget {
  const ClubShell({super.key, required this.profile, this.clubName, required this.onSignedOut});
  final Profile profile;
  final String? clubName;
  final VoidCallback onSignedOut;

  @override
  State<ClubShell> createState() => _ClubShellState();
}

class _ClubShellState extends State<ClubShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final club = widget.clubName;
    return Scaffold(
      body: IndexedStack(index: _tab, children: [
        RaceDayScreen(club: club),
        ClubClockScreen(club: club),
        MembersScreen(club: club),
        RacesScreen(club: club),
        ClubMoreScreen(profile: widget.profile, club: club, onSignedOut: widget.onSignedOut),
      ]),
      bottomNavigationBar: AvNavBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.timer_outlined), selectedIcon: Icon(Icons.timer), label: 'Race day'),
          NavigationDestination(icon: Icon(Icons.contactless_outlined), selectedIcon: Icon(Icons.contactless), label: 'Clocking'),
          NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups), label: 'Members'),
          NavigationDestination(icon: Icon(Icons.emoji_events_outlined), selectedIcon: Icon(Icons.emoji_events), label: 'Races'),
          NavigationDestination(icon: Icon(Icons.menu), label: 'More'),
        ],
      ),
    );
  }
}
