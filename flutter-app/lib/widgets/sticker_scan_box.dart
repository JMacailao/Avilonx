// The camera box above the scratch code (Clocking → Sticker): tap it to start
// the camera; it reads the sticker's code, fills it in and stops by itself
// (the camera is never left running in the background).
// Members: only what is inside the orange frame is read (frameOnly), and only a
// 6-digit scratch code is taken (accept: sixDigitCode); other barcodes, such as
// the sticker's reference number, are skipped and the camera keeps looking.
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../theme.dart';

enum ScanBoxState { idle, scanning, read }

/// The member's scratch code: exactly 6 digits, else null.
String? sixDigitCode(String? text) {
  final code = (text ?? '').trim();
  return RegExp(r'^[0-9]{6}$').hasMatch(code) ? code : null;
}

String? _anyCode(String? text) {
  final code = (text ?? '').trim();
  return code.isEmpty ? null : code;
}

/// The orange frame inside the box (also the scan window when frameOnly).
const scanFrameInsets = EdgeInsets.fromLTRB(46, 30, 46, 40);

/// The frame in a box with an overlay: 128 from the top, 118 from the bottom, 20% from each side (as the website).
Rect overlayFrame(Size box) => Rect.fromLTRB(box.width * .2, 128, box.width * .8, box.height - 118);

class StickerScanBox extends StatefulWidget {
  const StickerScanBox({super.key, required this.onCode, this.height = 210, this.accept = _anyCode, this.frameOnly = false, this.skippedHint = 'Only the code is read. Aim the frame at it.', this.overlay});
  final ValueChanged<String> onCode;
  final double height;
  /// The code to take from what the camera read, or null to skip it and keep scanning.
  final String? Function(String? text) accept;
  final bool frameOnly;
  final String skippedHint;
  /// Shown over the box (the live race on member Clocking, like the website's
  /// has-overlay): the box grows to 400 and the frame sits between the overlay's
  /// top and bottom lines.
  final Widget? overlay;

  @override
  State<StickerScanBox> createState() => StickerScanBoxState();
}

class StickerScanBoxState extends State<StickerScanBox> {
  ScanBoxState state = ScanBoxState.idle;
  MobileScannerController? _camera;
  bool _light = false;
  bool _skipped = false;

  void start() {
    _camera?.dispose();
    setState(() {
      _camera = MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates);
      _light = false;
      _skipped = false;
      state = ScanBoxState.scanning;
    });
  }

  void _stop(ScanBoxState next) {
    final camera = _camera;
    setState(() {
      _camera = null;
      state = next;
    });
    camera?.dispose();
  }

  void found(Iterable<String?> values) {
    if (state != ScanBoxState.scanning) return;
    final seen = values.where((v) => (v ?? '').trim().isNotEmpty).toList();
    final value = seen.map(widget.accept).whereType<String>().firstOrNull;
    if (value == null) {
      if (seen.isNotEmpty && !_skipped) setState(() => _skipped = true);
      return;
    }
    _stop(ScanBoxState.read);
    widget.onCode(value);
  }

  void _found(BarcodeCapture capture) => found(capture.barcodes.map((b) => b.rawValue));

  @override
  void dispose() {
    _camera?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final camera = _camera;
    final scanning = state == ScanBoxState.scanning && camera != null;
    final over = widget.overlay != null;
    final hint = switch (state) {
      ScanBoxState.idle => 'Tap to scan the sticker',
      ScanBoxState.scanning => _skipped ? widget.skippedHint : "Point the camera at the sticker's clocking code",
      ScanBoxState.read => 'Code read ✓  ·  Tap to scan again',
    };
    return Semantics(
      button: !scanning,
      label: hint,
      child: GestureDetector(
        onTap: scanning ? null : start,
        child: Container(
          decoration: over
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AvColors.ink, width: 3),
                  boxShadow: const [BoxShadow(color: AvColors.ink, offset: Offset(5, 5))],
                )
              : null,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(over ? 15 : 18),
            child: Container(
              key: const Key('scan-box'),
              height: over ? 400 : widget.height,
              decoration: BoxDecoration(
                  gradient: over
                      ? const RadialGradient(center: Alignment(.4, -1), radius: 1.4, colors: [Color(0xFF1D3A7A), AvColors.navy])
                      : const RadialGradient(colors: [Color(0xFF3A4552), Color(0xFF11161C)], radius: 1.1)),
              child: LayoutBuilder(builder: (context, box) {
                final frame = over ? overlayFrame(box.biggest) : scanFrameInsets.deflateRect(Offset.zero & box.biggest);
                return Stack(fit: StackFit.expand, children: [
              if (scanning)
                MobileScanner(
                  controller: camera,
                  onDetect: _found,
                  scanWindow: widget.frameOnly ? frame : null,
                ),
              if (over) Positioned.fill(child: IgnorePointer(child: widget.overlay!)),
              Positioned.fromRect(rect: frame, child: const CustomPaint(painter: _CornersPainter())),
              if (!scanning)
                Positioned.fromRect(
                  rect: frame,
                  child: Center(child: Icon(state == ScanBoxState.read ? Icons.check_circle_outline : Icons.qr_code_scanner,
                      color: Colors.white.withValues(alpha: .85), size: over ? 48 : 56)),
                ),
              if (scanning)
                Positioned(
                  top: over ? frame.top - 6 : 10,
                  right: 10,
                  child: Material(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(20),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () async {
                        await camera.toggleTorch();
                        if (mounted) setState(() => _light = !_light);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(_light ? Icons.flashlight_on : Icons.flashlight_off, color: Colors.white, size: 16),
                          const SizedBox(width: 4),
                          const Text('Light', style: TextStyle(color: Colors.white, fontSize: 12)),
                        ]),
                      ),
                    ),
                  ),
                ),
              if (scanning)
                Positioned(
                  top: over ? frame.top - 6 : 10,
                  left: 10,
                  child: IconButton(
                    tooltip: 'Stop the camera',
                    style: IconButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white),
                    onPressed: () => _stop(ScanBoxState.idle),
                    icon: const Icon(Icons.close, size: 18),
                  ),
                ),
              Positioned(
                left: 8,
                right: 8,
                bottom: over ? 88 : 10,
                child: Text(hint, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600, shadows: [Shadow(color: Color(0xCC000000), blurRadius: 3)])),
              ),
            ]);
              }),
            ),
          ),
        ),
      ),
    );
  }
}

/// The four orange corners of the aiming frame.
class _CornersPainter extends CustomPainter {
  const _CornersPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = AvColors.orange
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const l = 26.0;
    final w = size.width, h = size.height;
    for (final (x, y, dx, dy) in [(0.0, 0.0, 1.0, 1.0), (w, 0.0, -1.0, 1.0), (0.0, h, 1.0, -1.0), (w, h, -1.0, -1.0)]) {
      canvas.drawLine(Offset(x, y), Offset(x + l * dx, y), p);
      canvas.drawLine(Offset(x, y), Offset(x, y + l * dy), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// The code line with SEND beside it (under the camera box).
class CodeSendRow extends StatelessWidget {
  const CodeSendRow({super.key, required this.controller, required this.onSend, this.busy = false, this.hint = 'Scan or type the code',
      this.fieldKey, this.sendKey, this.onChanged, this.capitals = false, this.sixDigits = false});
  final TextEditingController controller;
  final VoidCallback onSend;
  final bool busy, capitals;
  /// Digits only, at most 6 (the member's scratch code).
  final bool sixDigits;
  final String hint;
  final Key? fieldKey, sendKey;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: TextField(
            key: fieldKey,
            controller: controller,
            autocorrect: false,
            enableSuggestions: false,
            textCapitalization: capitals ? TextCapitalization.characters : TextCapitalization.none,
            keyboardType: sixDigits ? TextInputType.number : null,
            inputFormatters: sixDigits ? [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)] : null,
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => onSend(),
            onChanged: onChanged,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: 2, color: AvColors.blueDeep),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: const TextStyle(fontSize: 16, letterSpacing: 0, fontWeight: FontWeight.w500),
              filled: false,
              border: const UnderlineInputBorder(borderSide: BorderSide(color: AvColors.blueDeep, width: 3)),
              enabledBorder: const UnderlineInputBorder(borderSide: BorderSide(color: AvColors.blueDeep, width: 3)),
              focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: AvColors.orange, width: 3)),
              contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
            ),
          ),
        ),
        const SizedBox(width: 12),
        FilledButton(
          key: sendKey,
          onPressed: busy ? null : onSend,
          style: FilledButton.styleFrom(
            backgroundColor: AvColors.orange,
            foregroundColor: Colors.white,
            minimumSize: const Size(96, 52),
            textStyle: const TextStyle(fontFamily: fontFamily, fontWeight: FontWeight.w800, fontSize: 15, letterSpacing: .6),
          ),
          child: busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white)) : const Text('SEND'),
        ),
      ]);
}

/// The answer under SEND: green (clocked), blue (already clocked) or red (not clocked).
class ScanResultCard extends StatelessWidget {
  const ScanResultCard({super.key, required this.status, required this.title, required this.detail, this.onReceipt, this.more = const []});
  final String status, title, detail;
  final VoidCallback? onReceipt;
  /// Other clubs' races: also clocked, or not clocked and why.
  final List<String> more;

  @override
  Widget build(BuildContext context) {
    final (fg, bg, icon) = switch (status) {
      'accepted' => (AvColors.ok, AvColors.okBg, Icons.check_circle),
      'duplicate' => (AvColors.blueDeep, AvColors.blueLight, Icons.info_outline),
      _ => (AvColors.bad, AvColors.badBg, Icons.error_outline),
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14), border: Border.all(color: fg.withValues(alpha: .35))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: fg),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 15)),
            const SizedBox(height: 2),
            Text(detail, style: TextStyle(color: fg)),
            if (more.isNotEmpty)
              Padding(
                key: const Key('scan-more'),
                padding: const EdgeInsets.only(top: 4),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final line in more) Text(line, style: TextStyle(color: fg, fontSize: 13)),
                ]),
              ),
            if (onReceipt != null)
              TextButton(
                style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 32), foregroundColor: fg),
                onPressed: onReceipt,
                child: const Text('See receipt'),
              ),
          ]),
        ),
      ]),
    );
  }
}
