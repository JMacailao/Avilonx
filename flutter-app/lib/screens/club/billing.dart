// Club → Billing (club administrator): the club's credits, how to pay (the
// Super Admin's payment methods, with QR codes), buy credits (reference number
// or receipt photo; the Super Admin approves), the requests and the credit history.
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../api.dart';
import '../../format.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

class BillingScreen extends StatefulWidget {
  const BillingScreen({super.key, this.club});
  final String? club;

  @override
  State<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends State<BillingScreen> {
  Map<String, dynamic>? _status;
  List<Map<String, dynamic>> _methods = [], _requests = [], _ledger = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final status = await Api.creditStatus();
      final r = await Future.wait([Api.paymentMethods().catchError((_) => <Map<String, dynamic>>[]), Api.creditRequests(), Api.creditLedger()]);
      if (!mounted) return;
      setState(() {
        _status = status;
        _methods = r[0];
        _requests = r[1];
        _ledger = r[2];
        _error = null;
      });
    } catch (error) {
      if (mounted) setState(() => _error = errorText(error));
    }
  }

  Future<void> _buy() async {
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => BuyCreditsSheet(clubId: (_status?['club_id'] as num?)?.toInt(), methods: _methods.map((m) => '${m['label']}').toList()),
    );
    if (done == true) _load();
  }

  Future<void> _cancel(Map<String, dynamic> r) async {
    try {
      await Api.cancelCreditRequest((r['id'] as num).toInt());
      if (mounted) showMessage(context, 'Request cancelled.');
    } catch (error) {
      if (mounted) showMessage(context, errorText(error), error: true);
    }
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final balance = (_status?['balance'] as num?)?.toDouble() ?? 0, price = (_status?['bird_price'] as num?)?.toDouble() ?? 0;
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(key: const Key('buy-credits'), onPressed: _buy, icon: const Icon(Icons.add_card), label: const Text('Buy credits')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: EdgeInsets.zero, children: [
          AvHeader(title: 'Billing', club: widget.club, subtitle: 'Credits', pigeon: 'pigeon-side'),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (_error != null) ...[Note(_error!, kind: NoteKind.bad), const SizedBox(height: 10)],
              SectionCard(
                title: '${balance.toStringAsFixed(0)} credits',
                subtitle: price > 0 ? 'About ${(balance / price).floor()} birds · ${price.toStringAsFixed(2)} credits per bird (non-refundable)' : 'Entering birds is free right now.',
                icon: Icons.account_balance_wallet_outlined,
                child: (_status?['pending'] as num? ?? 0) > 0
                    ? Note('${_status!['pending']} request(s) waiting for approval: ${_status!['pending_credits']} credits.', kind: NoteKind.warn)
                    : const SizedBox.shrink(),
              ),
              if (_methods.isNotEmpty) ...[
                const SizedBox(height: 12),
                SectionCard(
                  title: 'How to pay',
                  icon: Icons.payments_outlined,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    for (final m in _methods)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          if ((m['qr_path'] ?? '') != '')
                            Padding(
                              padding: const EdgeInsets.only(right: 12),
                              child: GestureDetector(
                                onTap: () => showDialog(context: context, builder: (_) => Dialog(child: Image.network(Backend.fileUrl('payment-qr', '${m['qr_path']}')))),
                                child: Image.network(Backend.fileUrl('payment-qr', '${m['qr_path']}'), width: 72, height: 72, errorBuilder: (_, _, _) => const Icon(Icons.qr_code, size: 48)),
                              ),
                            ),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('${m['label']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                              if (m['account_name'] != null) Text('${m['account_name']}'),
                              if (m['account_number'] != null) SelectableText('${m['account_number']}', style: const TextStyle(fontWeight: FontWeight.w700, color: AvColors.blueDeep)),
                              if (m['note'] != null) Text('${m['note']}', style: const TextStyle(color: AvColors.muted, fontSize: 13)),
                            ]),
                          ),
                        ]),
                      ),
                  ]),
                ),
              ],
            ]),
          ),
          if (_requests.isNotEmpty) const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 4), child: Text('Credit requests', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
          for (final r in _requests)
            ListTile(
              title: Text('${r['credits']} credits · ${r['pay_method']}', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text([phDateTime(r['requested_at'], seconds: false), if (r['receipt_no'] != null) 'Receipt ${r['receipt_no']}', if (r['decision_note'] != null) '${r['decision_note']}'].join(' · ')),
              trailing: r['status'] == 'pending'
                  ? TextButton(onPressed: () => _cancel(r), child: const Text('Cancel'))
                  : Pill('${r['status']}', kind: r['status'] == 'approved' ? NoteKind.ok : NoteKind.bad),
            ),
          if (_ledger.isNotEmpty) const Padding(padding: EdgeInsets.fromLTRB(16, 12, 16, 4), child: Text('Credit history', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
          for (final l in _ledger)
            ListTile(
              dense: true,
              title: Text(switch (l['kind']) {
                'entry' => 'Bird entered: ${l['pigeon_ring'] ?? ''} · ${l['race_name'] ?? ''}',
                'purchase' => 'Credits bought (${l['note'] ?? ''})',
                'starter' => 'Free starting credits',
                _ => 'Adjusted: ${l['note'] ?? ''}',
              }),
              subtitle: Text(phDateTime(l['created_at'], seconds: false)),
              trailing: Text('${(l['change'] as num) > 0 ? '+' : ''}${(l['change'] as num).toStringAsFixed(0)}',
                  style: TextStyle(fontWeight: FontWeight.w800, color: (l['change'] as num) > 0 ? AvColors.ok : AvColors.bad)),
            ),
          const SizedBox(height: 90),
        ]),
      ),
    );
  }
}

class BuyCreditsSheet extends StatefulWidget {
  const BuyCreditsSheet({super.key, this.clubId, required this.methods});
  final int? clubId;
  final List<String> methods;

  @override
  State<BuyCreditsSheet> createState() => _BuyCreditsSheetState();
}

class _BuyCreditsSheetState extends State<BuyCreditsSheet> {
  final _credits = TextEditingController(text: '500'), _ref = TextEditingController(), _note = TextEditingController();
  late String _method = widget.methods.isNotEmpty ? widget.methods.first : 'Cash';
  List<int>? _receipt;
  bool _sending = false;

  @override
  void dispose() {
    _credits.dispose();
    _ref.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final n = int.tryParse(_credits.text.trim());
    if (n == null || n < 100 || n > 1000000) return showMessage(context, 'Buy from 100 to 1,000,000 credits.', error: true);
    if (_method != 'Cash' && _ref.text.trim().length < 3 && _receipt == null) return showMessage(context, 'Enter the payment reference number or add a photo of the receipt.', error: true);
    setState(() => _sending = true);
    try {
      String? path;
      if (_receipt != null) {
        path = '${widget.clubId}/${DateTime.now().millisecondsSinceEpoch}.jpg';
        await Api.uploadReceipt(path, _receipt!, 'image/jpeg');
      }
      await Api.requestCredits(n, _method, _ref.text.trim(), _note.text.trim(), path);
      if (!mounted) return;
      showMessage(context, 'Request sent. The Super Admin will check the payment and approve it.');
      Navigator.pop(context, true);
    } catch (error) {
      if (mounted) showMessage(context, errorText(error), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final methods = {...widget.methods, 'Cash'}.toList();
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.viewInsetsOf(context).bottom + 16),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Buy credits', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const Text('1 credit = ₱1. Pay first, then send the reference number or receipt.', style: TextStyle(color: AvColors.muted)),
          const SizedBox(height: 12),
          TextField(key: const Key('buy-amount'), controller: _credits, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Credits (100 or more)')),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _method,
            decoration: const InputDecoration(labelText: 'Paid by'),
            items: [for (final m in methods) DropdownMenuItem(value: m, child: Text(m))],
            onChanged: (v) => setState(() => _method = v ?? 'Cash'),
          ),
          const SizedBox(height: 10),
          TextField(controller: _ref, decoration: const InputDecoration(labelText: 'Reference number')),
          const SizedBox(height: 10),
          TextField(controller: _note, decoration: const InputDecoration(labelText: 'Note (optional)')),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () async {
              final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 85);
              if (file != null) {
                final bytes = await file.readAsBytes();
                if (mounted) setState(() => _receipt = bytes);
              }
            },
            icon: Icon(_receipt == null ? Icons.receipt_long : Icons.check_circle),
            label: Text(_receipt == null ? 'Add receipt photo (optional)' : 'Receipt photo added'),
          ),
          const SizedBox(height: 14),
          MainButton(label: 'Send request', icon: Icons.send, busy: _sending, onPressed: _send),
        ]),
      ),
    );
  }
}
