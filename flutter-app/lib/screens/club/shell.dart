// The club screens for administrators and staff: Race day, Clocking, Members,
// Races and More (race entries, Show up, bird bonding, race points, results, my
// coordinates; administrators also billing, club settings and entry remarks).
import 'package:material_ui/material_ui.dart';

import '../../api.dart';
import '../../widgets/neo_nav.dart';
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
      bottomNavigationBar: NeoNavBar(
        selected: _tab,
        onSelect: (i) => setState(() => _tab = i),
        items: const [
          NeoNavItem(Icons.timer_outlined, 'Race day', selectedIcon: Icons.timer),
          NeoNavItem(Icons.contactless_outlined, 'Clocking', selectedIcon: Icons.contactless),
          NeoNavItem(Icons.groups_outlined, 'Members', selectedIcon: Icons.groups),
          NeoNavItem(Icons.emoji_events_outlined, 'Races', selectedIcon: Icons.emoji_events),
          NeoNavItem(Icons.menu, 'More'),
        ],
      ),
    );
  }
}
