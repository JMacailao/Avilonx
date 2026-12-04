// The email used for "Forgot password": save it, then confirm it from the link
// the server emails (only a confirmed email can reset the password).
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../theme.dart';
import 'common.dart';

class EmailCard extends StatefulWidget {
  const EmailCard({super.key});

  @override
  State<EmailCard> createState() => _EmailCardState();
}

class _EmailCardState extends State<EmailCard> {
  final _email = TextEditingController();
  String? _saved;
  bool _confirmed = false, _busy = false, _loaded = false;

  @override
  void initState() {
    super.initState();
    Api.emailStatus().then((s) {
      if (!mounted) return;
      setState(() {
        _saved = s['email'] as String?;
        _confirmed = s['confirmed'] == true;
        _email.text = _saved ?? '';
        _loaded = true;
      });
    }).catchError((_) {
      if (mounted) setState(() => _loaded = true);
    });
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) showMessage(context, errorText(error), error: true);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _save() => _run(() async {
        final s = await Api.setEmail(_email.text);
        _saved = s['email'] as String?;
        _confirmed = s['confirmed'] == true;
        if (_saved != null && !_confirmed) {
          try {
            await Api.sendEmailConfirmation();
          } on ApiException catch (e) {
            if (e.code != 'NOT_SET_UP') rethrow;
            if (mounted) showMessage(context, 'Email saved. The server cannot send emails yet: ask the Super Admin to set up email, then tap Send link again.');
            return;
          }
          if (mounted) showMessage(context, 'Saved. Open the link we emailed to $_saved to confirm it.');
        } else if (mounted) {
          showMessage(context, _saved == null ? 'Email removed.' : 'Email saved.');
        }
      });

  @override
  Widget build(BuildContext context) => SectionCard(
        title: 'Email for password reset',
        subtitle: 'If you forget your password, a reset link is sent here.',
        icon: Icons.alternate_email,
        child: !_loaded
            ? const Center(child: CircularProgressIndicator())
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (_saved != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Note(_confirmed ? '$_saved is confirmed.' : '$_saved is not confirmed yet: open the link we emailed.', kind: _confirmed ? NoteKind.ok : NoteKind.warn),
                  ),
                TextField(key: const Key('email-input'), controller: _email, keyboardType: TextInputType.emailAddress, autocorrect: false, decoration: const InputDecoration(labelText: 'Email')),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: FilledButton(onPressed: _busy ? null : _save, child: const Text('Save email'))),
                  if (_saved != null && !_confirmed) ...[
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => _run(() async {
                                await Api.sendEmailConfirmation();
                                if (mounted) showMessage(this.context, 'Confirmation link sent to $_saved.');
                              }),
                      child: const Text('Send link again', style: TextStyle(color: AvColors.blue)),
                    ),
                  ],
                ]),
              ]),
      );
}
