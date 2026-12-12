// Shared pieces in the website's racing style: the blue striped header with the
// pigeon and checkered strip, the orange main button, info / success boxes,
// section cards and pills (black outlines, hard shadows).
import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Diagonal racing stripes, like the website's banner (-55°, 14px gap, 12px light stripe).
class RacingStripes extends CustomPainter {
  const RacingStripes({this.color = const Color(0x29FFFFFF)});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    // 12px light stripes every 26px, leaning 55° like the website's banner.
    const period = 31.7, stripe = 14.6; // 26px and 12px measured across the stripes
    final run = size.height * 0.7; // tan(35°): how far a stripe leans over the height
    for (var x = -run; x < size.width; x += period) {
      canvas.drawPath(
        Path()
          ..moveTo(x, size.height)
          ..lineTo(x + stripe, size.height)
          ..lineTo(x + stripe + run, 0)
          ..lineTo(x + run, 0)
          ..close(),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(RacingStripes old) => old.color != color;
}

/// The black-and-white checkered strip under the header.
class CheckerStrip extends StatelessWidget {
  const CheckerStrip({super.key, this.size = 7});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        height: size * 2 + 2,
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: AvColors.ink, width: 3), bottom: BorderSide(color: AvColors.ink, width: 2))),
        child: CustomPaint(painter: _Checker(size), size: Size.infinite),
      );
}

class _Checker extends CustomPainter {
  const _Checker(this.cell);
  final double cell;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final black = Paint()..color = AvColors.ink;
    for (var row = 0; row * cell < size.height; row++) {
      for (var col = row.isOdd ? 1 : 0; col * cell < size.width; col += 2) {
        canvas.drawRect(Rect.fromLTWH(col * cell, row * cell, cell, cell), black);
      }
    }
  }

  @override
  bool shouldRepaint(_Checker old) => old.cell != cell;
}

/// A cut-out picture with a white sticker edge and a hard black shadow.
class Sticker extends StatelessWidget {
  const Sticker(this.asset, {super.key, this.width, this.alignment = Alignment.bottomRight});
  final String asset;
  final double? width;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    Widget copy(Color? tint, Offset at) => Transform.translate(
          offset: at,
          child: Image.asset(asset, fit: BoxFit.contain, alignment: alignment, width: width, excludeFromSemantics: true,
              color: tint, colorBlendMode: tint == null ? null : BlendMode.srcIn),
        );
    return Stack(children: [
      copy(AvColors.ink, const Offset(4, 4)),
      for (final o in const [Offset(2, 0), Offset(-2, 0), Offset(0, 2), Offset(0, -2)]) copy(Colors.white, o),
      copy(null, Offset.zero),
    ]);
  }
}

/// The blue racing header at the top of each screen: club name, title, a pigeon
/// and the checkered strip, like the website's banner.
class AvHeader extends StatelessWidget {
  const AvHeader({super.key, required this.title, this.club, this.pigeon = 'pigeon-front', this.subtitle});
  final String title;
  final String? club;
  final String? subtitle;
  final String pigeon;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    // A screen opened from a menu gets a back arrow (the phone's back button works too).
    final canGoBack = ModalRoute.of(context)?.canPop ?? false;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        color: AvColors.blue,
        child: CustomPaint(
          painter: const RacingStripes(),
          child: Container(
            padding: EdgeInsets.fromLTRB(canGoBack ? 12 : 16, top + 12, 96, 12),
            constraints: BoxConstraints(minHeight: top + 74),
            child: Stack(clipBehavior: Clip.none, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                if (canGoBack) ...[
                  Semantics(
                    button: true,
                    label: 'Back',
                    child: Material(
                      key: const Key('header-back'),
                      color: Colors.white,
                      shape: const NeoBorder(borderRadius: BorderRadius.all(Radius.circular(10)), shadow: 2),
                      child: InkWell(
                        customBorder: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        onTap: () => Navigator.of(context).maybePop(),
                        child: const SizedBox(width: 40, height: 40, child: Icon(Icons.arrow_back, color: AvColors.ink, semanticLabel: 'Back')),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    if (club != null && club!.isNotEmpty)
                      Text(club!.toUpperCase(), style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
                    Text(title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 25,
                          height: 1.15,
                          fontWeight: FontWeight.w800,
                          fontStyle: FontStyle.italic,
                          letterSpacing: -0.6,
                          shadows: [Shadow(color: AvColors.ink, offset: Offset(3, 3))],
                        )),
                    if (subtitle != null) ...[
                      const SizedBox(height: 3),
                      Text(subtitle!, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                    ],
                  ]),
                ),
              ]),
              Positioned(
                right: -92,
                bottom: -12,
                top: -8,
                child: Sticker('assets/images/$pigeon.webp', width: 84),
              ),
            ]),
          ),
        ),
      ),
      const CheckerStrip(),
    ]);
  }
}

/// The orange button for a screen's main action (outlined, with a hard shadow).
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
    final pressed = _down && enabled;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      excludeSemantics: true,
      child: Opacity(
        opacity: enabled ? 1 : 0.6,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          transform: Matrix4.translationValues(pressed ? 4 : 0, pressed ? 4 : 0, 0),
          decoration: neoBox(color: AvColors.orange, radius: 12, shadow: pressed ? 0 : 4),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: enabled ? widget.onPressed : null,
              onHighlightChanged: (v) => setState(() => _down = v),
              child: SizedBox(
                height: 54,
                child: Center(
                  child: widget.busy
                      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                      : Row(mainAxisSize: MainAxisSize.min, children: [
                          if (widget.icon != null) ...[Icon(widget.icon, color: Colors.white), const SizedBox(width: 10)],
                          Text(widget.label, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                        ]),
                ),
              ),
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
    final (bg, icon) = switch (kind) {
      NoteKind.info => (AvColors.blueLight, Icons.info_outline),
      NoteKind.ok => (AvColors.okBg, Icons.check_circle_outline),
      NoteKind.warn => (AvColors.warnBg, Icons.error_outline),
      NoteKind.bad => (AvColors.badBg, Icons.cancel_outlined),
    };
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: neoBox(color: bg, radius: 12, shadow: 2),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: AvColors.ink, size: 22),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: const TextStyle(color: AvColors.ink, fontSize: 14, height: 1.4, fontWeight: FontWeight.w600))),
      ]),
    );
  }
}

/// A white rounded card with an optional icon tile and heading.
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
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (title != null) ...[
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (icon != null) ...[
                Container(
                  width: 48,
                  height: 48,
                  decoration: neoBox(color: AvColors.blue, radius: 12, shadow: 2),
                  child: Icon(icon, color: Colors.white),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title!, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AvColors.ink, letterSpacing: -0.2)),
                  if (subtitle != null) Padding(padding: const EdgeInsets.only(top: 3), child: Text(subtitle!, style: const TextStyle(color: AvColors.muted, fontSize: 14, fontWeight: FontWeight.w500))),
                ]),
              ),
            ]),
            const SizedBox(height: 14),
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
    final bg = switch (kind) {
      NoteKind.info => Colors.white,
      NoteKind.ok => AvColors.okBg,
      NoteKind.warn => AvColors.warnBg,
      NoteKind.bad => AvColors.badBg,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999), border: Border.all(color: AvColors.ink, width: 2)),
      child: Text(text, style: const TextStyle(color: AvColors.ink, fontSize: 12, fontWeight: FontWeight.w800)),
    );
  }
}

/// The rank square of the website's results: gold, silver, bronze, then white.
class RankBadge extends StatelessWidget {
  const RankBadge(this.rank, {super.key, this.out = false, this.size = 36});
  final int? rank;
  /// Knocked out / rejected: red.
  final bool out;
  final double size;

  @override
  Widget build(BuildContext context) {
    final bg = out ? AvColors.badBg : switch (rank) { 1 => AvColors.gold, 2 => AvColors.silver, 3 => AvColors.bronze, _ => Colors.white };
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: neoBox(color: bg, radius: 10, shadow: 2),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(out ? 'KO' : rank == null ? '–' : '$rank',
              style: TextStyle(fontWeight: FontWeight.w800, fontStyle: FontStyle.italic, fontSize: size * .44, color: rank == 3 && !out ? Colors.white : AvColors.ink)),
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
        decoration: BoxDecoration(color: v == 'YB' ? AvColors.okBg : AvColors.blueLight, borderRadius: BorderRadius.circular(999), border: Border.all(color: AvColors.ink, width: 1.5)),
        child: Text(v, key: Key('age-$v'), style: const TextStyle(color: AvColors.ink, fontSize: 11, fontWeight: FontWeight.w800)),
      ),
    );
  }
}

void showMessage(BuildContext context, String text, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), backgroundColor: error ? AvColors.bad : AvColors.ink, behavior: SnackBarBehavior.floating));
}
