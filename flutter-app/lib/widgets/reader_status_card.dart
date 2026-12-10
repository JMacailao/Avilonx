// My races: the member's loft RFID readers (as on the website's dashboard): online
// or offline, last contact, and taps waiting to be sent. Nothing when the member
// has no reader.
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../format.dart';
import '../theme.dart';

String readerAgo(Object? value, [DateTime? now]) {
  final at = value == null ? null : DateTime.tryParse('$value');
  if (at == null) return 'never';
  final minutes = (now ?? DateTime.now()).toUtc().difference(at.toUtc()).inSeconds / 60;
  if (minutes < 1) return 'just now';
  if (minutes < 60) return '${minutes.round()} min ago';
  if (minutes < 1440) return '${(minutes / 60).round()} h ago';
  return phDateTime(value, seconds: false);
}

class ReaderStatusCard extends StatefulWidget {
  const ReaderStatusCard({super.key, this.load});
  final Future<List<Map<String, dynamic>>> Function()? load;

  @override
  State<ReaderStatusCard> createState() => _ReaderStatusCardState();
}

class _ReaderStatusCardState extends State<ReaderStatusCard> {
  List<Map<String, dynamic>> _readers = const [];

  @override
  void initState() {
    super.initState();
    (widget.load ?? Api.readerStatus)().then((r) {
      if (mounted) setState(() => _readers = r);
    }).catchError((_) {/* older server */});
  }

  @override
  Widget build(BuildContext context) {
    if (_readers.isEmpty) return const SizedBox.shrink();
    final many = _readers.length > 1;
    return Container(
      key: const Key('reader-status'),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: neoBox(),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Your loft reader${many ? 's' : ''}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          for (final r in _readers)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Icon(Icons.circle, size: 12, color: r['is_online'] == true ? AvColors.ok : AvColors.bad, semanticLabel: r['is_online'] == true ? 'Online' : 'Offline'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${many ? '${r['name']} · ' : ''}${r['is_online'] == true ? 'Online' : 'Offline'} · last contact ${readerAgo(r['last_heartbeat_at'] ?? r['last_seen_at'])}'),
                    if (((r['pending_taps'] as num?) ?? 0) > 0)
                      Text(
                        '${r['pending_taps']} tap${r['pending_taps'] == 1 ? '' : 's'} waiting to send. ${r['is_online'] == true ? 'Sending now.' : 'They are saved on the reader and are sent with their real tap time when it is back online, but only until the race is closed.'}',
                        style: const TextStyle(fontWeight: FontWeight.w700, color: AvColors.warn),
                      ),
                  ]),
                ),
              ]),
            ),
        ]),
      ),
    );
  }
}
