// Results as a picture to share (Messenger, Facebook, Viber…): a clean card
// with the race, the date and the ranking, made from the screen and shared.
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../theme.dart';

class ShareRow {
  const ShareRow({required this.rank, required this.name, required this.ring, required this.time, required this.speed});
  final String rank, name, ring, time, speed;
}

/// Opens the picture; "Share" sends it.
Future<void> showShareResults(BuildContext context, {required String title, required String subtitle, required List<ShareRow> rows}) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => ShareResultsPage(title: title, subtitle: subtitle, rows: rows)));

class ShareResultsPage extends StatefulWidget {
  const ShareResultsPage({super.key, required this.title, required this.subtitle, required this.rows});
  final String title, subtitle;
  final List<ShareRow> rows;

  @override
  State<ShareResultsPage> createState() => _ShareResultsPageState();
}

class _ShareResultsPageState extends State<ShareResultsPage> {
  final _card = GlobalKey();
  bool _busy = false;

  Future<void> _share() async {
    setState(() => _busy = true);
    try {
      final boundary = _card.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.5);
      final png = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
      await SharePlus.instance.share(ShareParams(
        files: [XFile.fromData(png, mimeType: 'image/png', name: 'avilonx-results.png')],
        text: '${widget.title} · ${widget.subtitle}',
      ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = widget.rows.take(30).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Share results')),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('share-results'),
        onPressed: _busy ? null : _share,
        icon: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.share),
        label: const Text('Share'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
        child: RepaintBoundary(
          key: _card,
          child: Container(
            color: Colors.white,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                decoration: const BoxDecoration(gradient: LinearGradient(colors: [AvColors.blueDeep, AvColors.blue])),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('AvilonX RESULTS', style: TextStyle(color: Color(0xFFFFB27A), fontWeight: FontWeight.w800, fontSize: 12, letterSpacing: 1.2)),
                  const SizedBox(height: 4),
                  Text(widget.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 20)),
                  Text(widget.subtitle, style: const TextStyle(color: Color(0xFFCBD8E6))),
                ]),
              ),
              for (final (i, r) in rows.indexed)
                Container(
                  color: i.isEven ? Colors.white : const Color(0xFFF4F7FB),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(children: [
                    SizedBox(width: 30, child: Text(r.rank, style: TextStyle(fontWeight: FontWeight.w900, color: r.rank == '1' ? AvColors.orangeDeep : AvColors.blueDeep, fontSize: 16))),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(r.name, style: const TextStyle(fontWeight: FontWeight.w800, color: AvColors.ink)),
                        Text('${r.ring} · ${r.time}', style: const TextStyle(color: AvColors.muted, fontSize: 12)),
                      ]),
                    ),
                    Text(r.speed, style: const TextStyle(fontWeight: FontWeight.w800, color: AvColors.ink)),
                  ]),
                ),
              if (widget.rows.length > rows.length)
                Padding(padding: const EdgeInsets.all(10), child: Text('+ ${widget.rows.length - rows.length} more on www.avilonx.site', style: const TextStyle(color: AvColors.muted))),
              const Padding(padding: EdgeInsets.all(10), child: Text('Speeds in m/min · www.avilonx.site', textAlign: TextAlign.center, style: TextStyle(color: AvColors.muted, fontSize: 11))),
            ]),
          ),
        ),
      ),
    );
  }
}
