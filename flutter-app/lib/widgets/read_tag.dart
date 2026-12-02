// Reads one NFC tag with the phone (Bird bonding: the bird's RFID tag).
import 'package:material_ui/material_ui.dart';
import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/nfc_manager_android.dart';

import '../format.dart';

/// The tag ID, or null when cancelled or NFC is not available.
Future<String?> readOneTag(BuildContext context) async {
  try {
    if (await NfcManager.instance.checkAvailability() != NfcAvailability.enabled) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Turn on NFC in the phone settings, or type the tag ID.')));
      }
      return null;
    }
  } catch (_) {
    return null;
  }
  if (!context.mounted) return null;
  final navigator = Navigator.of(context);
  final dialogContext = navigator.context;
  var done = false;
  await NfcManager.instance.startSession(
    pollingOptions: {NfcPollingOption.iso14443, NfcPollingOption.iso15693},
    onDiscovered: (tag) async {
      final id = NfcTagAndroid.from(tag)?.id;
      if (id == null || done) return;
      done = true;
      navigator.pop(uidFromBytes(id));
    },
  );
  final uid = await showDialog<String>(
    context: dialogContext,
    builder: (context) => AlertDialog(
      icon: const Icon(Icons.contactless, size: 48),
      title: const Text('Ready to read'),
      content: const Text("Hold the bird's tag against the back of the phone."),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel'))],
    ),
  );
  try {
    await NfcManager.instance.stopSession();
  } catch (_) {/* already stopped */}
  return uid;
}
