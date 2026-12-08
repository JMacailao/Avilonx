// Settings → Clock by Telegram (as on the website): connect Telegram, then clock a
// pigeon by sending its sticker's scratch code to the AvilonX bot. Hidden when the
// account cannot use it (not a member, or an older server).
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../format.dart';
import '../theme.dart';
import 'common.dart';

class TelegramCard extends StatefulWidget {
  const TelegramCard({super.key, this.status, this.link, this.unlink, this.open});
  /// For tests (default: the server, and opening Telegram).
  final Future<Map<String, dynamic>> Function()? status;
  final Future<String> Function()? link;
  final Future<void> Function()? unlink;
  final Future<void> Function(String url)? open;

  @override
  State<TelegramCard> createState() => _TelegramCardState();
}

class _TelegramCardState extends State<TelegramCard> {
  Map<String, dynamic>? _s;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool tell = false}) async {
    try {
      final s = await (widget.status ?? Api.telegramStatus)();
      if (!mounted) return;
      setState(() => _s = s);
      if (tell && s['linked'] == true) showMessage(context, 'Telegram is connected. Send a scratch code to clock.');
    } catch (_) {/* older server: no Telegram */}
  }

  Future<void> _open(String url) => (widget.open ?? (u) => launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication))(url);

  Future<void> _connect() async {
    try {
      final url = await (widget.link ?? Api.telegramLink)();
      await _open(url);
      if (mounted) showMessage(context, 'Telegram opened: press Start there, then come back and press Check.');
    } catch (e) {
      if (mounted) showMessage(context, errorText(e), error: true);
    }
  }

  Future<void> _disconnect() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Disconnect Telegram?'),
        content: const Text('You can no longer clock by Telegram until you connect it again.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(key: const Key('telegram-unlink-confirm'), onPressed: () => Navigator.pop(c, true), child: const Text('Disconnect')),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await (widget.unlink ?? Api.telegramUnlink)();
      if (mounted) showMessage(context, 'Telegram disconnected.');
      await _load();
    } catch (e) {
      if (mounted) showMessage(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    if (s == null || s['eligible'] != true) return const SizedBox.shrink();
    final bot = s['bot_username'] != null && '${s['bot_username']}'.isNotEmpty ? '@${s['bot_username']}' : 'the AvilonX bot';
    final linked = s['linked'] == true, ready = s['ready'] == true;
    Widget steps(List<String> lines) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, l) in lines.indexed) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${i + 1}. $l')),
        ]);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SectionCard(
        key: const Key('telegram-card'),
        title: 'Clock by Telegram',
        subtitle: linked ? 'Connected' : null,
        icon: Icons.send_outlined,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Connect your Telegram, then clock a pigeon by sending its sticker\'s scratch code to $bot. The bot answers right away. The arrival time is when AvilonX receives your message, the same as on Clocking.'
              '${s['reader_owner'] == true ? ' You also get each clock result there, because you own a loft reader.' : ''}',
              style: const TextStyle(color: AvColors.muted)),
          const SizedBox(height: 10),
          if (!ready)
            const Note('Telegram is not set up yet. The AvilonX Super Admin turns it on.')
          else if (linked) ...[
            steps(['Open the chat with $bot in Telegram.', 'Type or paste the scratch code of the arriving pigeon and send it.', 'The bot answers: Clocked with the time and speed, Already clocked, or why not.']),
            const SizedBox(height: 6),
            Text('Connected${s['linked_at'] != null ? ' ${phDateTime(s['linked_at'], seconds: false)}' : ''}. Every code you send is in History.', style: const TextStyle(fontSize: 12.5, color: AvColors.muted)),
            const SizedBox(height: 10),
            FilledButton.icon(key: const Key('telegram-open'), onPressed: () => _open('https://t.me/${s['bot_username'] ?? ''}'), icon: const Icon(Icons.open_in_new), label: const Text('Open Telegram')),
            const SizedBox(height: 6),
            OutlinedButton(key: const Key('telegram-unlink'), onPressed: _disconnect, child: const Text('Disconnect Telegram')),
          ] else ...[
            steps(['Press Connect Telegram. Telegram opens the AvilonX bot.', 'Press Start in Telegram. The bot says "Connected".', 'Come back here and press Check.']),
            const SizedBox(height: 10),
            FilledButton.icon(key: const Key('telegram-link'), onPressed: _connect, icon: const Icon(Icons.send), label: const Text('Connect Telegram')),
            const SizedBox(height: 6),
            OutlinedButton(key: const Key('telegram-check'), onPressed: () => _load(tell: true), child: const Text('Check')),
          ],
        ]),
      ),
    );
  }
}
