// Club → Entry remarks (club administrator): the remarks that can be ticked on
// race entries. Add, rename, hide or delete one.
import 'package:material_ui/material_ui.dart';

import '../../api.dart';
import '../../widgets/common.dart';

class RemarksScreen extends StatefulWidget {
  const RemarksScreen({super.key, this.club});
  final String? club;

  @override
  State<RemarksScreen> createState() => _RemarksScreenState();
}

class _RemarksScreenState extends State<RemarksScreen> {
  List<Map<String, dynamic>> _remarks = [];
  final _new = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _new.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await Api.remarks();
      if (mounted) {
        setState(() {
          _remarks = r;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = errorText(error));
    }
  }

  Future<void> _do(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (mounted) showMessage(context, errorText(error), error: true);
    }
    _load();
  }

  Future<void> _rename(Map<String, dynamic> r) async {
    final c = TextEditingController(text: '${r['label']}');
    final label = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Rename remark'),
        content: TextField(controller: c, autofocus: true, maxLength: 60),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(context, c.text.trim()), child: const Text('Save'))],
      ),
    );
    if (label != null && label.isNotEmpty) _do(() => Api.updateRemark((r['id'] as num).toInt(), {'label': label}));
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: EdgeInsets.zero, children: [
          AvHeader(title: 'Entry remarks', club: widget.club, subtitle: '${_remarks.length} remarks', pigeon: 'pigeon-side'),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              Expanded(child: TextField(key: const Key('remark-new'), controller: _new, maxLength: 60, decoration: const InputDecoration(labelText: 'New remark', counterText: ''))),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: () {
                  final label = _new.text.trim();
                  if (label.isEmpty) return;
                  _new.clear();
                  final order = _remarks.isEmpty ? 1 : ((_remarks.last['sort_order'] as num?)?.toInt() ?? 0) + 1;
                  _do(() => Api.addRemark(label, order));
                },
                child: const Text('Add'),
              ),
            ]),
          ),
          if (_error != null) Padding(padding: const EdgeInsets.all(16), child: Note(_error!, kind: NoteKind.bad)),
          for (final r in _remarks)
            ListTile(
              title: Text('${r['label']}', style: TextStyle(fontWeight: FontWeight.w700, decoration: r['is_active'] == false ? TextDecoration.lineThrough : null)),
              subtitle: Text(r['is_active'] == false ? 'Hidden' : 'Shown on race entries'),
              onTap: () => _rename(r),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Switch(value: r['is_active'] != false, onChanged: (v) => _do(() => Api.updateRemark((r['id'] as num).toInt(), {'is_active': v}))),
                IconButton(tooltip: 'Delete', onPressed: () => _do(() => Api.deleteRemark((r['id'] as num).toInt())), icon: const Icon(Icons.delete_outline)),
              ]),
            ),
          const SizedBox(height: 30),
        ]),
      );
}
