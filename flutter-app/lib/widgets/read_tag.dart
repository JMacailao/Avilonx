// Reads one NFC tag with the phone (Bird bonding: the bird's RFID tag).
import 'package:material_ui/material_ui.dart';
import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/nfc_manager_android.dart';

import '../format.dart';

/// The tag ID, or null when cancelled or NFC is not available.
Future<String?> readOneTag(BuildContext context) => showDialog<String>(context: context, builder: (_) => const _ReadTagDialog());

class _ReadTagDialog extends StatefulWidget {
  const _ReadTagDialog();

  @override
  State<_ReadTagDialog> createState() => _ReadTagDialogState();
}

class _ReadTagDialogState extends State<_ReadTagDialog> {
  String _text = "Hold the bird's tag against the back of the phone.";
  bool _session = false, _done = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      if (await NfcManager.instance.checkAvailability() != NfcAvailability.enabled) {
        if (mounted) setState(() => _text = 'NFC is off or missing. Turn on NFC in the phone settings, or type the tag ID.');
        return;
      }
      await NfcManager.instance.startSession(
        pollingOptions: {NfcPollingOption.iso14443, NfcPollingOption.iso15693},
        onDiscovered: (tag) async {
          final id = NfcTagAndroid.from(tag)?.id;
          if (id == null || _done || !mounted) return;
          _done = true;
          Navigator.of(context).pop(uidFromBytes(id));
        },
      );
      _session = true;
    } catch (error) {
      if (mounted) setState(() => _text = 'NFC is not ready: $error');
    }
  }

  @override
  void dispose() {
    if (_session) NfcManager.instance.stopSession().catchError((_) {});
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        icon: const Icon(Icons.contactless, size: 48),
        title: const Text('Ready to read'),
        content: Text(_text),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel'))],
      );
}
