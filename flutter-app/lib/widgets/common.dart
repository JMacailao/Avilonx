// Shared pieces in Apple's style (Human Interface Guidelines): the large-title
// header with the pigeon, the filled main button, info / success boxes, inset
// grouped sections, pills and rank badges.
import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// A cut-out picture (the pigeon). Kept as a widget so callers don't change;
/// in Apple's style it is drawn plain, without an outline or shadow.
class Sticker extends StatelessWidget {
  const Sticker(this.asset, {super.key, this.width, this.alignment = Alignment.bottomRight});
  final String asset;
  final double? width;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) =>
      Image.asset(asset, fit: BoxFit.contain, alignment: alignment, width: width, excludeFromSemantics: true);
}

/// The top of each screen, in the style of Apple's large-title navigation bar:
/// a back chevron when the screen was opened from a menu, the club name, the
/// title in Large Title (34 pt bold) and a small pigeon.
class AvHeader extends StatelessWidget {
  const AvHeader({super.key, required this.title, this.club, this.pigeon = 'pigeon-front', this.subtitle});
  final String title;
  final String? club;
  final String? subtitle;
  final String pigeon;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    // A screen opened from a menu gets a back button (the phone's back button works too).
    final canGoBack = ModalRoute.of(context)?.canPop ?? false;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, top + (canGoBack ? 0 : 12), 16, 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        if (canGoBack)
          Semantics(
            button: true,
            label: 'Back',
            excludeSemantics: true,
            child: GestureDetector(
              key: const Key('header-back'),
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(context).maybePop(),
              child: const SizedBox(
                height: 44,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.arrow_back_ios_new, color: AvColors.blue, size: 20),
                  SizedBox(width: 4),
                  Text('Back', style: TextStyle(color: AvColors.blue, fontSize: 17, letterSpacing: -0.4)),
                ]),
              ),
            ),
          ),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                if (club != null && club!.isNotEmpty)
                  Text(club!, style: const TextStyle(color: AvColors.muted, fontSize: 13, fontWeight: FontWeight.w600, letterSpacing: -0.1)),
                const SizedBox(height: 2),
                Text(title, style: Theme.of(context).textTheme.displaySmall),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, style: const TextStyle(color: AvColors.muted, fontSize: 15, letterSpacing: -0.2)),
                ],
              ]),
            ),
          ),
          const SizedBox(width: 12),
          Image.asset('assets/images/$pigeon.webp', fit: BoxFit.contain, alignment: Alignment.bottomRight, width: 60, height: 60, excludeFromSemantics: true),
        ]),
      ]),
    );
  }
}

/// The screen's main action: Apple's large filled button (tint, 50 pt, 12 pt corners).
/// Pressed: it dims, as Apple buttons do.
class MainButton extends StatefulWidget {
  const MainButton({super.key, required this.label, required this.onPressed, this.icon, this.busy = false});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;

  @override
  State<MainButton> createState() => _MainButtonState();
}

class _MainButtonState extends State<MainButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null && !widget.busy;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: enabled ? widget.onPressed : null,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 120),
          opacity: !enabled && !widget.busy ? 0.45 : (_down ? 0.7 : 1),
          child: Container(
            constraints: const BoxConstraints(minHeight: 50),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(color: AvColors.blue, borderRadius: BorderRadius.circular(AvRadius.control)),
            child: Center(
              child: widget.busy
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                  : Row(mainAxisSize: MainAxisSize.min, children: [
                      if (widget.icon != null) ...[Icon(widget.icon, color: Colors.white, size: 22), const SizedBox(width: 8)],
                      Flexible(child: Text(widget.label, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: -0.4))),
                    ]),
            ),
          ),
        ),
      ),
    );
  }
}

enum NoteKind { info, ok, warn, bad }

/// A light coloured box with an icon and text.
class Note extends StatelessWidget {
  const Note(this.text, {super.key, this.kind = NoteKind.info});
  final String text;
  final NoteKind kind;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = switch (kind) {
      NoteKind.info => (AvColors.blueLight, AvColors.blueDeep, Icons.info_outline),
      NoteKind.ok => (AvColors.okBg, AvColors.ok, Icons.check_circle_outline),
      NoteKind.warn => (AvColors.warnBg, AvColors.warn, Icons.error_outline),
      NoteKind.bad => (AvColors.badBg, AvColors.bad, Icons.cancel_outlined),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AvRadius.card)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: fg, size: 22),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: TextStyle(color: fg, fontSize: 15, height: 20 / 15, letterSpacing: -0.2))),
      ]),
    );
  }
}

/// An inset grouped section: a white rounded card with an optional icon tile
/// (white symbol on a tinted rounded square, as in Settings) and heading.
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, this.title, this.subtitle, this.icon, required this.child});
  final String? title;
  final String? subtitle;
  final IconData? icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (title != null) ...[
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (icon != null) ...[
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: AvColors.blue, borderRadius: BorderRadius.circular(9)),
                  child: Icon(icon, color: Colors.white, size: 22),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title!, style: Theme.of(context).textTheme.titleMedium),
                  if (subtitle != null) Padding(padding: const EdgeInsets.only(top: 3), child: Text(subtitle!, style: const TextStyle(color: AvColors.muted, fontSize: 15, height: 20 / 15, letterSpacing: -0.2))),
                ]),
              ),
            ]),
            const SizedBox(height: 12),
          ],
          child,
        ]),
      ),
    );
  }
}

/// A small coloured pill (Open, Verified, DQ…).
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.kind = NoteKind.info});
  final String text;
  final NoteKind kind;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (kind) {
      NoteKind.info => (AvColors.fill, const Color(0xFF3A3A3C)),
      NoteKind.ok => (AvColors.okBg, AvColors.ok),
      NoteKind.warn => (AvColors.warnBg, AvColors.warn),
      NoteKind.bad => (AvColors.badBg, AvColors.bad),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Text(text, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}

/// The rank badge: a circle in gold, silver or bronze for the podium, then grey.
class RankBadge extends StatelessWidget {
  const RankBadge(this.rank, {super.key, this.out = false, this.size = 36});
  final int? rank;
  /// Knocked out / rejected: red.
  final bool out;
  final double size;

  @override
  Widget build(BuildContext context) {
    final bg = out ? AvColors.badBg : switch (rank) { 1 => AvColors.gold, 2 => AvColors.silver, 3 => AvColors.bronze, _ => AvColors.fill };
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(out ? 'KO' : rank == null ? '–' : '$rank',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: size * .42, color: out ? AvColors.bad : AvColors.ink)),
        ),
      ),
    );
  }
}

/// YB (young bird) or OB (old bird) tag beside a ring number; nothing when not set.
class AgeTag extends StatelessWidget {
  const AgeTag(this.value, {super.key});
  final Object? value;

  @override
  Widget build(BuildContext context) {
    final v = '${value ?? ''}';
    if (v != 'YB' && v != 'OB') return const SizedBox.shrink();
    return Tooltip(
      message: v == 'YB' ? 'Young bird' : 'Old bird',
      child: Container(
        margin: const EdgeInsets.only(left: 6),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
        decoration: BoxDecoration(color: v == 'YB' ? AvColors.okBg : AvColors.blueLight, borderRadius: BorderRadius.circular(999)),
        child: Text(v, key: Key('age-$v'), style: TextStyle(color: v == 'YB' ? AvColors.ok : AvColors.blueDeep, fontSize: 11, fontWeight: FontWeight.w600)),
      ),
    );
  }
}

void showMessage(BuildContext context, String text, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), backgroundColor: error ? AvColors.bad : null, behavior: SnackBarBehavior.floating));
}
