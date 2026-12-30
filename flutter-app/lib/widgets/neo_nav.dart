// The phone bottom bar in the style of Apple's tab bar: the bar colour with a
// hairline on top, icon over an 11 pt label, the open tab in the key colour.
// (Names kept from the earlier racing style; `center` no longer raises a tab.)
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
  /// Kept for callers; Apple's tab bar gives every tab the same weight.
  final int? center;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return DecoratedBox(
      decoration: const BoxDecoration(color: AvColors.chrome, border: Border(top: BorderSide(color: AvColors.line, width: 0.5))),
      child: Padding(
        padding: EdgeInsets.only(bottom: bottom),
        child: Row(children: [
          for (final (i, item) in items.indexed) Expanded(child: _Tab(item: item, on: i == selected, onTap: () => onSelect(i))),
        ]),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.item, required this.on, required this.onTap});
  final NeoNavItem item;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = on ? AvColors.blue : AvColors.muted;
    return Semantics(
      selected: on,
      button: true,
      label: item.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
            child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(on ? item.selectedIcon ?? item.icon : item.icon, color: fg, size: 25),
              const SizedBox(height: 2),
              Text(item.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w500)),
            ]),
          ),
        ),
      ),
    );
  }
}
