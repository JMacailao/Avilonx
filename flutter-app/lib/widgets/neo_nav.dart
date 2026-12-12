// The phone bottom bar in the website's style: a white floating bar with a black
// outline and hard shadow; the open screen is a blue outlined tile. The member's
// Clocking (center) is an orange tile raised above the bar, as on the website.
import 'package:material_ui/material_ui.dart';

import '../theme.dart';

class NeoNavItem {
  const NeoNavItem(this.icon, this.label, {this.selectedIcon});
  final IconData icon;
  final IconData? selectedIcon;
  final String label;
}

class NeoNavBar extends StatelessWidget {
  const NeoNavBar({super.key, required this.items, required this.selected, required this.onSelect, this.center});
  final List<NeoNavItem> items;
  final int selected;
  final ValueChanged<int> onSelect;
  /// The index of the raised orange item, if any.
  final int? center;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(8, center != null ? 0 : 6, 12, bottom > 0 ? bottom : 10),
      child: Container(
        decoration: neoBox(radius: 20, width: 3),
        padding: const EdgeInsets.all(5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final (i, item) in items.indexed)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: _Tile(item: item, on: i == selected, raised: i == center, onTap: () => onSelect(i)),
              ),
            ),
        ]),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.item, required this.on, required this.raised, required this.onTap});
  final NeoNavItem item;
  final bool on, raised;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final filled = on || raised;
    final bg = raised ? AvColors.orange : (on ? AvColors.blue : Colors.transparent);
    final fg = filled ? Colors.white : AvColors.ink;
    final tile = Semantics(
      selected: on,
      button: true,
      label: item.label,
      excludeSemantics: true,
      child: Material(
        color: bg,
        shape: filled
            ? NeoBorder(borderRadius: const BorderRadius.all(Radius.circular(12)), shadow: raised && on ? 4 : 2)
            : const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
        child: InkWell(
          customBorder: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
          onTap: onTap,
          child: SizedBox(
            height: raised ? 68 : 54,
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(on ? item.selectedIcon ?? item.icon : item.icon, color: fg, size: raised ? 28 : 22),
              const SizedBox(height: 3),
              Text(item.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w800)),
            ]),
          ),
        ),
      ),
    );
    // The raised tile pokes above the bar.
    return raised ? Transform.translate(offset: const Offset(0, -8), child: tile) : tile;
  }
}
