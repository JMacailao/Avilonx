// The camera box above the scratch code (Clocking → Sticker): tap it to start
// the camera; it reads the sticker's code, fills it in and stops by itself
// (the camera is never left running in the background).
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../theme.dart';

enum ScanBoxState { idle, scanning, read }

class StickerScanBox extends StatefulWidget {
  const StickerScanBox({super.key, required this.onCode, this.height = 210});
  final ValueChanged<String> onCode;
  final double height;

  @override
  State<StickerScanBox> createState() => StickerScanBoxState();
}

class StickerScanBoxState extends State<StickerScanBox> {
  ScanBoxState state = ScanBoxState.idle;
  MobileScannerController? _camera;
  bool _light = false;

  void start() {
    _camera?.dispose();
    setState(() {
      _camera = MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates);
      _light = false;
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

  void _found(BarcodeCapture capture) {
    final value = capture.barcodes.map((b) => b.rawValue).whereType<String>().where((v) => v.trim().isNotEmpty).firstOrNull;
    if (value == null || state != ScanBoxState.scanning) return;
    _stop(ScanBoxState.read);
    widget.onCode(value.trim());
  }

  @override
  void dispose() {
    _camera?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final camera = _camera;
    final scanning = state == ScanBoxState.scanning && camera != null;
    final hint = switch (state) {
      ScanBoxState.idle => 'Tap to scan the sticker',
      ScanBoxState.scanning => "Point the camera at the sticker's clocking code",
      ScanBoxState.read => 'Code read ✓  ·  Tap to scan again',
    };
    return Semantics(
      button: !scanning,
      label: hint,
      child: GestureDetector(
        onTap: scanning ? null : start,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Container(
            key: const Key('scan-box'),
            height: widget.height,
            decoration: const BoxDecoration(gradient: RadialGradient(colors: [Color(0xFF3A4552), Color(0xFF11161C)], radius: 1.1)),
            child: Stack(fit: StackFit.expand, children: [
              if (scanning) MobileScanner(controller: camera, onDetect: _found),
              const Padding(padding: EdgeInsets.fromLTRB(46, 30, 46, 40), child: CustomPaint(painter: _CornersPainter())),
              if (!scanning)
                Center(
                  child: Icon(state == ScanBoxState.read ? Icons.check_circle_outline : Icons.qr_code_scanner,
                      color: Colors.white.withValues(alpha: .85), size: 56),
                ),
              if (scanning)
                Positioned(
                  top: 10,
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
                  top: 10,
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
                bottom: 10,
                child: Text(hint, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
              ),
            ]),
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
      this.fieldKey, this.sendKey, this.onChanged, this.capitals = false});
  final TextEditingController controller;
  final VoidCallback onSend;
  final bool busy, capitals;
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
            backgroundColor: AvColors.orangeDeep,
            foregroundColor: Colors.white,
            minimumSize: const Size(96, 52),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            textStyle: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, letterSpacing: .6),
          ),
          child: busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white)) : const Text('SEND'),
        ),
      ]);
}

/// The answer under SEND: green (clocked), blue (already clocked) or red (not clocked).
class ScanResultCard extends StatelessWidget {
  const ScanResultCard({super.key, required this.status, required this.title, required this.detail, this.onReceipt});
  final String status, title, detail;
  final VoidCallback? onReceipt;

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
