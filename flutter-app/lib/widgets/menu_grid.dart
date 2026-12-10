// The "More" menus: big tiles in groups (two per row on a phone, three on a
// tablet), so every screen of the website is one tap away.
import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// One tile: a screen to open (or an action).
class MenuTile {
  const MenuTile(this.key, this.icon, this.title, this.subtitle, {this.adminOnly = false});
  final String key;
  final IconData icon;
  final String title;
  final String subtitle;
  final bool adminOnly;
}

/// A group of tiles under a heading.
class MenuGroup {
  const MenuGroup(this.title, this.tiles);
  final String title;
  final List<MenuTile> tiles;
}

/// The groups a club administrator sees; staff see the same without [MenuTile.adminOnly].
const clubMenu = [
  MenuGroup('Race day', [
    MenuTile('club-entries', Icons.playlist_add_check, 'Race entries', 'Enter birds, remove entries'),
    MenuTile('club-scan-sheet', Icons.document_scanner_outlined, 'Scan race sheet', 'Photo of the loading form'),
    MenuTile('club-showup', Icons.verified_outlined, 'Show up', 'Verify clocked birds'),
    MenuTile('club-shared-entries', Icons.call_split, 'Shared entries', 'Entries other clubs sent here'),
    MenuTile('club-check-sticker', Icons.rule, 'Check sticker', 'Codes that did not match'),
    MenuTile('club-race-results', Icons.leaderboard_outlined, 'Results', 'Ranking of each race'),
    MenuTile('club-overall', Icons.emoji_events_outlined, 'Overall results', 'Points over several laps'),
    MenuTile('club-results', Icons.trending_up, 'Results by date', 'Public results, any club'),
  ]),
  MenuGroup('Members & birds', [
    MenuTile('club-join-requests', Icons.person_add_alt_1_outlined, 'Member requests', 'Members asking to join', adminOnly: true),
    MenuTile('club-birds', Icons.flutter_dash, 'Bird bonding', 'Ring, photo, RFID tag'),
    MenuTile('club-readers', Icons.sensors, 'Loft readers', 'RFID readers in the lofts'),
  ]),
  MenuGroup('Places', [
    MenuTile('club-points', Icons.place_outlined, 'Race points', 'Release points'),
    MenuTile('club-coordinates', Icons.my_location, 'My coordinates', 'Your spot from the GPS'),
  ]),
  MenuGroup('Club', [
    MenuTile('club-history', Icons.manage_history, 'Change history', 'Who changed what'),
    MenuTile('club-team', Icons.badge_outlined, 'Team accounts', 'Administrators and staff', adminOnly: true),
    MenuTile('club-billing', Icons.account_balance_wallet_outlined, 'Billing', 'Credits and purchases', adminOnly: true),
    MenuTile('club-settings', Icons.settings_outlined, 'Club settings', 'Sticker rule, devices', adminOnly: true),
    MenuTile('club-remarks', Icons.label_outline, 'Entry remarks', 'Remarks on entries', adminOnly: true),
  ]),
];

/// The member's More menu.
const memberMenu = [
  MenuGroup('My birds and loft', [
    MenuTile('member-birds', Icons.flutter_dash, 'My birds', 'Bonded birds and tags'),
    MenuTile('member-coordinates', Icons.my_location, 'My coordinates', 'Your loft from the GPS'),
  ]),
  MenuGroup('Results', [
    MenuTile('member-overall', Icons.emoji_events_outlined, 'Overall results', 'My birds over several laps'),
  ]),
  MenuGroup('My clubs', [
    MenuTile('member-join', Icons.group_add_outlined, 'Join a club', 'Race with another club'),
  ]),
];

/// The groups for this account: administrator-only tiles left out for staff.
List<MenuGroup> menuFor(List<MenuGroup> groups, {required bool admin}) => [
      for (final g in groups)
        if (g.tiles.any((t) => admin || !t.adminOnly)) MenuGroup(g.title, [for (final t in g.tiles) if (admin || !t.adminOnly) t]),
    ];

/// The tiles of [groups], each opening [onOpen] with its key. [badges]: a number on a tile (e.g. requests waiting).
class MenuGrid extends StatelessWidget {
  const MenuGrid({super.key, required this.groups, required this.onOpen, this.badges = const {}});
  final List<MenuGroup> groups;
  final void Function(String key) onOpen;
  final Map<String, int> badges;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final columns = box.maxWidth >= 600 ? 3 : 2;
        const gap = 12.0;
        final width = (box.maxWidth - gap * (columns - 1)) / columns;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final g in groups) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
              child: Text(g.title.toUpperCase(), style: const TextStyle(color: AvColors.ink, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
            ),
            Wrap(spacing: gap, runSpacing: gap, children: [
              for (final t in g.tiles) SizedBox(width: width, child: _Tile(tile: t, badge: badges[t.key] ?? 0, onTap: () => onOpen(t.key))),
            ]),
          ],
        ]);
      });
}

class _Tile extends StatelessWidget {
  const _Tile({required this.tile, required this.badge, required this.onTap});
  final MenuTile tile;
  final int badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: neoBox(radius: 16, shadow: 3),
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: Key(tile.key),
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Semantics(
          hint: tile.subtitle,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 100),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: neoBox(
                          color: AvColors.blueLight,
                          radius: 12,
                          shadow: 0,
                        ),
                        child: Icon(tile.icon, color: AvColors.blue),
                      ),
                      const Spacer(),
                      if (badge > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AvColors.orange,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: AvColors.ink, width: 1.5),
                          ),
                          child: Text(
                            '$badge',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    tile.title,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                      color: AvColors.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
