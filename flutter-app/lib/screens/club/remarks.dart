// Club → Entry remarks (club administrator), like the website page: the remarks
// that can be ticked on race entries. Add (with suggestions), move up or down,
// rename, hide or delete one. A remark can be linked to one overall category or to
// several (SS → SUPERSET and KNOCKOUT): birds entered with it count in each of
// those categories' laps. Each link shows as a chip with × to unlink.
import 'package:material_ui/material_ui.dart';

import '../../api.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

typedef RemarkLink = Future<void> Function(int remarkId, int categoryId, {bool replace, bool unlink});

const remarkSuggestions = ['Vaccinated', 'Fee paid', 'Pooling paid', 'Late entry', 'Young bird', 'Re-ring', 'Needs checking'];

/// "🏆 SUPERSET · 3 laps · min 900 m/min · knockout", as on the website.
String overallLinkText(Map<String, dynamic> c) {
  final laps = (c['laps'] as List? ?? const []);
  final mins = {for (final l in laps) ((l as Map)['cutoff'] as num?) ?? 0}.toList()..sort();
  String n(num v) => v == v.roundToDouble() ? '${v.toInt()}' : '$v';
  final min = mins.isEmpty ? '' : mins.length == 1 ? 'min ${n(mins.first)} m/min' : 'min ${n(mins.first)}–${n(mins.last)} m/min';
  return [
    '🏆 ${c['name']}',
    '${laps.length} lap${laps.length == 1 ? '' : 's'}',
    if (min.isNotEmpty) min,
    if (c['kind'] == 'knockout') 'knockout',
  ].join(' · ');
}

class RemarksScreen extends StatefulWidget {
  const RemarksScreen({super.key, this.club, this.loadRemarks, this.loadCategories, this.link});
  final String? club;
  /// For tests (default: the server).
  final Future<List<Map<String, dynamic>>> Function()? loadRemarks;
  final Future<List<Map<String, dynamic>>> Function()? loadCategories;
  final RemarkLink? link;

  @override
  State<RemarksScreen> createState() => _RemarksScreenState();
}

class _RemarksScreenState extends State<RemarksScreen> {
  List<Map<String, dynamic>> _remarks = [];
  List<Map<String, dynamic>> _categories = [];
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
      final r = await (widget.loadRemarks ?? Api.remarks)();
      List<Map<String, dynamic>> cats;
      try {
        cats = await (widget.loadCategories ?? Api.overallCategories)();
      } catch (_) {
        cats = []; // older server: no overall categories
      }
      if (mounted) {
        setState(() {
          _remarks = r;
          _categories = cats;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = errorText(error));
    }
  }

  List<Map<String, dynamic>> _linksOf(Map<String, dynamic> r) => [for (final c in _categories) if (c['remark_id'] == r['id']) c];
  String _names(List<Map<String, dynamic>> list) => list.map((c) => c['name']).join(', ');

  Future<void> _do(Future<void> Function() action, [String? done]) async {
    try {
      await action();
      if (done != null && mounted) showMessage(context, done);
    } catch (error) {
      if (mounted) showMessage(context, error is ApiException && error.code == '23505' ? 'That remark is already on the list.' : errorText(error), error: true);
    }
    await _load();
  }

  Future<bool> _confirm(String title, String text, String yes) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: Text(text),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
            FilledButton(key: const Key('remark-confirm'), onPressed: () => Navigator.pop(c, true), child: Text(yes)),
          ],
        ),
      ) ==
      true;

  void _add(String label) {
    final clean = label.trim();
    if (clean.isEmpty) return;
    _new.clear();
    final order = _remarks.isEmpty ? 1 : ((_remarks.last['sort_order'] as num?)?.toInt() ?? 0) + 1;
    _do(() => Api.addRemark(clean, order), 'Remark "$clean" added.');
  }

  /// Swap with the remark above (-1) or below (+1).
  Future<void> _move(int index, int by) async {
    final other = index + by;
    if (other < 0 || other >= _remarks.length) return;
    await _do(() async {
      for (final (pos, item) in _remarks.indexed) {
        final order = pos == index ? other : pos == other ? index : pos;
        await Api.updateRemark((item['id'] as num).toInt(), {'sort_order': order});
      }
    });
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
    c.dispose();
    if (label == null || label.isEmpty || label == r['label']) return;
    final linked = _linksOf(r);
    _do(() => Api.updateRemark((r['id'] as num).toInt(), {'label': label}),
        linked.isNotEmpty ? 'Remark renamed. ${_names(linked)} and the race entries with "${r['label']}" now use "$label".' : 'Remark renamed. Entries saved before keep the old name.');
  }

  Future<void> _toggle(Map<String, dynamic> r, bool on) async {
    final linked = _linksOf(r);
    if (!on && linked.isNotEmpty &&
        !await _confirm('Hide ${r['label']}?', '"${r['label']}" is linked to ${_names(linked)}. Hidden, it can\'t be ticked on new race entries, so new birds can\'t join ${_names(linked)}.', 'Hide')) {
      return;
    }
    _do(() => Api.updateRemark((r['id'] as num).toInt(), {'is_active': on}), on ? '"${r['label']}" is offered again.' : '"${r['label']}" is hidden from new entries.');
  }

  Future<void> _delete(Map<String, dynamic> r) async {
    if (!await _confirm('Delete ${r['label']}?', 'Delete the remark "${r['label']}"? Entries that already have it keep it.', 'Delete')) return;
    _do(() => Api.deleteRemark((r['id'] as num).toInt()), 'Remark "${r['label']}" deleted.');
  }

  /// Link to one more category; a category linked to another remark asks first.
  Future<void> _link(Map<String, dynamic> r, int categoryId) async {
    final link = widget.link ?? Api.linkRemarkOverall;
    final remarkId = (r['id'] as num).toInt();
    final cat = _categories.where((c) => c['id'] == categoryId).firstOrNull;
    try {
      try {
        await link(remarkId, categoryId);
      } on ApiException catch (e) {
        if (e.code != 'P0010') rethrow;
        if (!await _confirm('Replace the link?', e.message, 'Replace')) return await _load();
        await link(remarkId, categoryId, replace: true);
      }
      await _load();
      if (!mounted) return;
      final all = _linksOf(r);
      showMessage(context, '"${r['label']}" is linked to ${cat?['name'] ?? 'the category'}: birds entered with ${r['label']} count there.${all.length > 1 ? ' It now feeds ${_names(all)}.' : ''}');
    } catch (e) {
      if (mounted) showMessage(context, errorText(e), error: true);
      await _load();
    }
  }

  Future<void> _unlink(Map<String, dynamic> r, Map<String, dynamic> cat) async {
    if (!await _confirm('Unlink ${r['label']}?',
        'Unlink "${r['label']}" from ${cat['name']}? Birds entered with ${r['label']} no longer count in ${cat['name']} until a remark is linked to it.', 'Unlink')) {
      return;
    }
    await _do(() => (widget.link ?? Api.linkRemarkOverall)((r['id'] as num).toInt(), (cat['id'] as num).toInt(), unlink: true),
        '"${r['label']}" is no longer linked to ${cat['name']}.');
  }

  Widget _row(int index, Map<String, dynamic> r) {
    final id = (r['id'] as num).toInt();
    final active = r['is_active'] != false && r['is_active'] != 0;
    final links = _linksOf(r);
    final free = [for (final c in _categories) if (!links.contains(c)) c];
    return Card(
      key: Key('remark-$id'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: InkWell(
                onTap: () => _rename(r),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${r['label']}', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, decoration: active ? null : TextDecoration.lineThrough)),
                  Text(active ? 'Shown on race entries · tap to rename' : 'Hidden', style: const TextStyle(fontSize: 12.5, color: AvColors.muted)),
                ]),
              ),
            ),
            IconButton(tooltip: 'Move up', onPressed: index == 0 ? null : () => _move(index, -1), icon: const Icon(Icons.arrow_upward)),
            IconButton(tooltip: 'Move down', onPressed: index == _remarks.length - 1 ? null : () => _move(index, 1), icon: const Icon(Icons.arrow_downward)),
            Switch(value: active, onChanged: (v) => _toggle(r, v)),
            IconButton(tooltip: 'Delete', onPressed: () => _delete(r), icon: const Icon(Icons.delete_outline)),
          ]),
          if (links.isNotEmpty)
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final c in links)
                InputChip(
                  key: Key('remark-chip-$id-${c['id']}'),
                  label: Text(overallLinkText(c)),
                  backgroundColor: AvColors.blueLight,
                  deleteIcon: const Icon(Icons.close, size: 18),
                  deleteButtonTooltipMessage: 'Unlink',
                  onDeleted: () => _unlink(r, c),
                ),
            ]),
          if (free.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8, right: 8),
              child: DropdownButtonFormField<int>(
                key: Key('remark-link-$id'),
                isExpanded: true,
                initialValue: null,
                decoration: InputDecoration(isDense: true, labelText: links.isEmpty ? 'Overall category' : '+ Link category', prefixIcon: const Icon(Icons.emoji_events_outlined)),
                hint: Text(links.isEmpty ? 'Not linked' : '+ Link category'),
                items: [
                  for (final c in free)
                    DropdownMenuItem(value: (c['id'] as num).toInt(), child: Text('${c['name']}${c['remark_label'] != null ? ' (now ${c['remark_label']})' : ''}', overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => v == null ? null : _link(r, v),
              ),
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final suggestions = [for (final s in remarkSuggestions) if (!_remarks.any((r) => '${r['label']}'.toLowerCase() == s.toLowerCase())) s];
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: EdgeInsets.zero, children: [
        AvHeader(title: 'Entry remarks', club: widget.club, subtitle: '${_remarks.length} remark${_remarks.length == 1 ? '' : 's'}', pigeon: 'pigeon-side'),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Row(children: [
            Expanded(
              child: TextField(
                key: const Key('remark-new'),
                controller: _new,
                maxLength: 60,
                onSubmitted: _add,
                decoration: const InputDecoration(labelText: 'Add a remark', hintText: 'e.g. Vaccinated, Fee paid, Late entry', counterText: ''),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(key: const Key('remark-add'), onPressed: () => _add(_new.text), child: const Text('Add')),
          ]),
        ),
        if (suggestions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(spacing: 6, runSpacing: 4, children: [
              for (final s in suggestions) ActionChip(label: Text(s), onPressed: () => _add(s)),
            ]),
          ),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Text('Link a remark to an overall category (made on Overall results): birds entered with it count in that category\'s laps. One remark can feed several categories.',
              style: TextStyle(fontSize: 12.5, color: AvColors.muted)),
        ),
        if (_error != null) Padding(padding: const EdgeInsets.all(16), child: Note(_error!, kind: NoteKind.bad)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final (i, r) in _remarks.indexed) _row(i, r)]),
        ),
        const SizedBox(height: 30),
      ]),
    );
  }
}
