// Shared pieces, in the website's style: the striped blue header with the pigeon and
// chequered edge, the orange main button, notes, outlined cards, pills and the bottom bar.
import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// The blue header at the top of each screen, as on the website: solid blue with light
/// diagonal stripes, the club name, a heavy italic title, a pigeon, and a chequered-flag edge.
class AvHeader extends StatelessWidget {
  const AvHeader({
    super.key,
    required this.title,
    this.club,
    this.pigeon = 'pigeon-front',
    this.subtitle,
  });
  final String title;
  final String? club;
  final String? subtitle;
  final String pigeon;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    // A screen opened from a menu gets a back arrow (the phone's back button works too).
    final canGoBack = ModalRoute.of(context)?.canPop ?? false;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CustomPaint(
          painter: const _StripesPainter(),
          child: Container(
            padding: EdgeInsets.fromLTRB(
              canGoBack ? 6 : 20,
              top + (canGoBack ? 4 : 14),
              116,
              16,
            ),
            constraints: BoxConstraints(minHeight: top + 82), // + the 14px chequered edge = the old 96px header
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (canGoBack)
                      Padding(
                        padding: const EdgeInsets.only(top: 6, right: 8),
                        child: Material(
                          color: Colors.white,
                          shape: const RoundedRectangleBorder(
                            borderRadius: BorderRadius.all(Radius.circular(12)),
                            side: neoBorder,
                          ),
                          child: InkWell(
                            key: const Key('header-back'),
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => Navigator.of(context).maybePop(),
                            child: const Tooltip(
                              message: 'Back',
                              child: SizedBox(
                                width: 44,
                                height: 44,
                                child: Icon(
                                  Icons.arrow_back,
                                  color: AvColors.ink,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(top: canGoBack ? 6 : 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (club != null && club!.isNotEmpty)
                              Text(
                                club!.toUpperCase(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            const SizedBox(height: 2),
                            Text(
                              title,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 27,
                                height: 1.1,
                                fontWeight: FontWeight.w800,
                                fontStyle: FontStyle.italic,
                                letterSpacing: -0.6,
                                shadows: [
                                  Shadow(
                                    color: AvColors.ink,
                                    offset: Offset(2.5, 2.5),
                                  ),
                                ],
                              ),
                            ),
                            if (subtitle != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                subtitle!,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                Positioned(
                  right: -108,
                  bottom: -16,
                  top: -6,
                  child: Image.asset(
                    'assets/images/$pigeon.webp',
                    fit: BoxFit.contain,
                    alignment: Alignment.bottomRight,
                    width: 108,
                    excludeFromSemantics: true,
                  ),
                ),
              ],
            ),
          ),
        ),
        const CheckerStrip(),
      ],
    );
  }
}

/// Light diagonal stripes on solid blue (the website's --neo-stripes).
class _StripesPainter extends CustomPainter {
  const _StripesPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = AvColors.blue);
    final stripe = Paint()
      ..color = const Color(0x29FFFFFF)
      ..strokeWidth = 12;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (double x = -size.height; x < size.width + size.height; x += 26) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height * 0.7, 0),
        stripe,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// The chequered-flag edge under the header (black and white squares).
class CheckerStrip extends StatelessWidget {
  const CheckerStrip({super.key, this.square = 7});
  final double square;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: square * 2,
    child: CustomPaint(painter: _CheckerPainter(square)),
  );
}

class _CheckerPainter extends CustomPainter {
  const _CheckerPainter(this.s);
  final double s;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final black = Paint()..color = AvColors.ink;
    for (var row = 0; row * s < size.height; row++) {
      for (var col = row % 2; col * s < size.width; col += 2) {
        canvas.drawRect(Rect.fromLTWH(col * s, row * s, s, s), black);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CheckerPainter oldDelegate) =>
      oldDelegate.s != s;
}

/// The orange button for a screen's main action: black outline and a hard shadow;
/// pressing it pushes it into its shadow, as on the website.
class MainButton extends StatefulWidget {
  const MainButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
  });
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
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      excludeSemantics: true,
      child: Opacity(
        opacity: enabled ? 1 : 0.6,
        child: AnimatedContainer(
          duration: still ? Duration.zero : const Duration(milliseconds: 90),
          transform: Matrix4.translationValues(
            pressed ? 4 : 0,
            pressed ? 4 : 0,
            0,
          ),
          decoration: neoBox(
            color: AvColors.orange,
            radius: 14,
            shadow: pressed ? 0 : 4,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: enabled ? widget.onPressed : null,
              onHighlightChanged: (v) => setState(() => _down = v),
              child: SizedBox(
                height: 56,
                child: Center(
                  child: widget.busy
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        )
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (widget.icon != null) ...[
                              Icon(widget.icon, color: Colors.white),
                              const SizedBox(width: 10),
                            ],
                            Flexible(
                              child: Text(
                                widget.label,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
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

/// A coloured box with an icon and text, outlined in black like the website's notices.
class Note extends StatelessWidget {
  const Note(this.text, {super.key, this.kind = NoteKind.info});
  final String text;
  final NoteKind kind;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = switch (kind) {
      NoteKind.info => (AvColors.blueLight, AvColors.ink, Icons.info_outline),
      NoteKind.ok => (AvColors.okBg, AvColors.ok, Icons.check_circle_outline),
      NoteKind.warn => (AvColors.warnBg, AvColors.warn, Icons.error_outline),
      NoteKind.bad => (AvColors.badBg, AvColors.bad, Icons.cancel_outlined),
    };
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: neoBox(color: bg, radius: 14, shadow: 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: fg, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: fg,
                fontSize: 14,
                height: 1.4,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A white card with a black outline and a hard shadow, an optional icon tile and heading.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    this.title,
    this.subtitle,
    this.icon,
    required this.child,
  });
  final String? title;
  final String? subtitle;
  final IconData? icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: neoBox(),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Container(
                    width: 44,
                    height: 44,
                    decoration: neoBox(
                      color: AvColors.blueLight,
                      radius: 12,
                      shadow: 0,
                    ),
                    child: Icon(icon, color: AvColors.blue),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title!,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AvColors.ink,
                          letterSpacing: -0.2,
                        ),
                      ),
                      if (subtitle != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(
                            subtitle!,
                            style: const TextStyle(
                              color: AvColors.muted,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
          ],
          child,
        ],
      ),
    );
  }
}

/// A small coloured pill (Open, Verified, DQ…) with a black outline, as on the website.
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.kind = NoteKind.info});
  final String text;
  final NoteKind kind;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (kind) {
      NoteKind.info => (AvColors.blueLight, AvColors.ink),
      NoteKind.ok => (AvColors.okBg, AvColors.ok),
      NoteKind.warn => (AvColors.warnBg, AvColors.warn),
      NoteKind.bad => (AvColors.badBg, AvColors.bad),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AvColors.ink, width: 1.5),
      ),
      child: Text(
        text,
        style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w800),
      ),
    );
  }
}

/// The bottom bar of both apps: white with a black top edge; the open tab is a blue
/// outlined tile with a white icon (the website's phone bar).
class AvNavBar extends StatelessWidget {
  const AvNavBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.destinations,
  });
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<Widget> destinations;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(top: neoBorder),
    ),
    child: NavigationBar(
      height: 68,
      elevation: 0,
      selectedIndex: selectedIndex,
      onDestinationSelected: onDestinationSelected,
      destinations: destinations,
    ),
  );
}

void showMessage(BuildContext context, String text, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), backgroundColor: error ? AvColors.bad : AvColors.navy, behavior: SnackBarBehavior.floating));
}
