// Club → Bird bonding: each bird's ring, name, colour, loft, photo and RFID tag
// (read with the phone's NFC), bonded to its member. Retire or bring back a bird.
import 'dart:math';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../api.dart';
import '../../format.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/read_tag.dart';

class BirdsScreen extends StatefulWidget {
  const BirdsScreen({super.key, this.club, this.clubId});
  final String? club;
  final int? clubId;

  @override
  State<BirdsScreen> createState() => _BirdsScreenState();
}

class _BirdsScreenState extends State<BirdsScreen> {
  List<Map<String, dynamic>> _birds = [], _members = [];
  String _query = '';
  bool _loading = true, _retired = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final r = await Future.wait([Api.allBirds(), Api.membersFull()]);
      if (!mounted) return;
      setState(() {
        _birds = r[0];
        _members = r[1];
        _error = null;
      });
    } catch (error) {
      if (mounted) setState(() => _error = errorText(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _owner(Object? id) => '${_members.where((m) => m['id'] == id).firstOrNull?['full_name'] ?? 'Member'}';

  Future<void> _open([Map<String, dynamic>? bird]) async {
    if (_members.isEmpty) return showMessage(context, 'Add members first.', error: true);
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => BirdFormPage(bird: bird, members: _members, clubId: widget.clubId)));
    if (changed == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final shown = _birds
        .where((b) => (b['status'] == 'retired') == _retired)
        .where((b) => q.isEmpty || '${b['ring_number']} ${b['bird_name']} ${b['nfc_tag'] ?? ''} ${_owner(b['member_id'])}'.toLowerCase().contains(q))
        .toList();
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(key: const Key('add-bird'), onPressed: () => _open(), icon: const Icon(Icons.add), label: const Text('Bond a bird')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: EdgeInsets.zero, children: [
          AvHeader(title: 'Bird bonding', club: widget.club, subtitle: '${_birds.where((b) => b['status'] != 'retired').length} active birds', pigeon: 'pigeon-curious'),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search ring, name, tag or member'), onChanged: (v) => setState(() => _query = v)),
              const SizedBox(height: 8),
              SegmentedButton<bool>(
                segments: const [ButtonSegment(value: false, label: Text('Active')), ButtonSegment(value: true, label: Text('Retired'))],
                selected: {_retired},
                onSelectionChanged: (s) => setState(() => _retired = s.first),
              ),
            ]),
          ),
          if (_error != null) Padding(padding: const EdgeInsets.all(16), child: Note(_error!, kind: NoteKind.bad)),
          if (_loading && _birds.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator())),
          if (!_loading && shown.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Note('No birds here.')),
          for (final b in shown)
            ListTile(
              key: Key('bird-${b['id']}'),
              leading: Icon(b['bond_type'] == 'ring' ? Icons.tag : Icons.contactless, color: AvColors.blueDeep),
              title: Row(children: [
                Flexible(child: Text('${b['ring_number']} · ${b['bird_name']}', style: const TextStyle(fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis)),
                AgeTag(b['age_class']),
              ]),
              subtitle: Text('${_owner(b['member_id'])} · ${b['color']}${b['nfc_tag'] != null ? ' · Tag ${formatNfcUid('${b['nfc_tag']}')}' : ''}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _open(b),
            ),
          const SizedBox(height: 90),
        ]),
      ),
    );
  }
}

class BirdFormPage extends StatefulWidget {
  const BirdFormPage({super.key, this.bird, required this.members, this.clubId});
  final Map<String, dynamic>? bird;
  final List<Map<String, dynamic>> members;
  final int? clubId;

  @override
  State<BirdFormPage> createState() => _BirdFormPageState();
}

class _BirdFormPageState extends State<BirdFormPage> {
  Map<String, dynamic>? get b => widget.bird;
  late int? _memberId = (b?['member_id'] as num?)?.toInt();
  late final _ring = TextEditingController(text: '${b?['ring_number'] ?? ''}');
  late final _name = TextEditingController(text: '${b?['bird_name'] ?? ''}');
  late final _color = TextEditingController(text: '${b?['color'] ?? ''}');
  late final _loft = TextEditingController(text: '${b?['loft_name'] ?? ''}');
  late final _year = TextEditingController(text: b?['hatch_year'] == null ? '' : '${b!['hatch_year']}');
  late final _tag = TextEditingController(text: '${b?['nfc_tag'] ?? ''}');
  late String _sex = '${b?['sex'] ?? ''}', _bond = '${b?['bond_type'] ?? 'rfid'}';
  // YB (young bird) / OB (old bird): follows the hatch year (this year = YB) until picked by hand.
  late String _age = '${b?['age_class'] ?? ''}';
  late bool _agePicked = _age.isNotEmpty;
  List<int>? _photo;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_ring, _name, _color, _loft, _year, _tag]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _takePhoto(ImageSource source) async {
    final file = await ImagePicker().pickImage(source: source, maxWidth: 1280, maxHeight: 1280, imageQuality: 82);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (mounted) setState(() => _photo = bytes);
  }

  Future<void> _readTag() async {
    final uid = await readOneTag(context);
    if (uid != null && mounted) setState(() => _tag.text = uid);
  }

  Future<void> _save() async {
    if (_memberId == null) return showMessage(context, 'Choose the member.', error: true);
    if ([_ring, _name, _color, _loft].any((c) => c.text.trim().isEmpty)) return showMessage(context, 'Enter the ring number, name, colour and loft.', error: true);
    if (_sex != 'cock' && _sex != 'hen') return showMessage(context, 'Choose the bird\'s sex: Cock or Hen.', error: true);
    if (_age != 'YB' && _age != 'OB') return showMessage(context, 'Tag the bird YB (young bird) or OB (old bird).', error: true);
    String? tag;
    if (_bond == 'rfid') {
      tag = normalizeNfcUid(_tag.text);
      if (tag == null) return showMessage(context, 'Read or type the bird\'s RFID tag (or choose Ring only).', error: true);
    }
    if (b == null && _photo == null) return showMessage(context, 'Take a photo of the bird.', error: true);
    setState(() => _saving = true);
    try {
      String? photoPath;
      if (_photo != null) {
        photoPath = '${widget.clubId ?? 'club'}/$_memberId/${DateTime.now().millisecondsSinceEpoch}-${Random().nextInt(1 << 30).toRadixString(36)}.jpg';
        await Api.uploadBirdPhoto(photoPath, _photo!);
      }
      await Api.saveBird((b?['id'] as num?)?.toInt(), {
        'member_id': _memberId,
        'ring_number': _ring.text.trim(),
        'bird_name': _name.text.trim(),
        'color': _color.text.trim(),
        'loft_name': _loft.text.trim(),
        'sex': _sex,
        'age_class': _age,
        'hatch_year': int.tryParse(_year.text.trim()),
        'bond_type': _bond,
        'nfc_tag': tag,
        'nfc_read_with': tag == null ? null : 'phone',
        'photo_path': ?photoPath,
      });
      if (!mounted) return;
      showMessage(context, b == null ? 'Bird bonded.' : 'Bird saved.');
      Navigator.pop(context, true);
    } catch (error) {
      if (mounted) showMessage(context, errorText(error), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _retire() async {
    final retiring = b!['status'] != 'retired';
    try {
      await Api.saveBird((b!['id'] as num).toInt(), {'status': retiring ? 'retired' : 'active'});
      if (!mounted) return;
      showMessage(context, retiring ? 'Bird retired.' : 'Bird is active again.');
      Navigator.pop(context, true);
    } catch (error) {
      if (mounted) showMessage(context, errorText(error), error: true);
    }
  }

  Widget _text(TextEditingController c, String label, {TextInputType? type, TextCapitalization caps = TextCapitalization.none}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(controller: c, keyboardType: type, textCapitalization: caps, decoration: InputDecoration(labelText: label)),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(b == null ? 'Bond a bird' : 'Edit bird'), actions: [
          if (b != null) TextButton(onPressed: _retire, child: Text(b!['status'] == 'retired' ? 'Bring back' : 'Retire')),
        ]),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          SectionCard(
            title: 'Bird',
            icon: Icons.flutter_dash,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              DropdownButtonFormField<int>(
                initialValue: _memberId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Member *'),
                items: [for (final m in widget.members) DropdownMenuItem(value: (m['id'] as num).toInt(), child: Text('${m['full_name']} (${m['member_no'] ?? '—'})', overflow: TextOverflow.ellipsis))],
                onChanged: (v) => setState(() {
                  _memberId = v;
                  if (_loft.text.trim().isEmpty) _loft.text = '${widget.members.firstWhere((m) => m['id'] == v)['loft_name'] ?? ''}';
                }),
              ),
              const SizedBox(height: 12),
              _text(_ring, 'Ring number *', caps: TextCapitalization.characters),
              _text(_name, 'Bird name *'),
              _text(_color, 'Colour *'),
              _text(_loft, 'Loft *'),
              Row(children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    key: const Key('bird-sex'),
                    initialValue: _sex.isEmpty ? null : _sex,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Sex *'),
                    hint: const Text('Choose'),
                    items: const [DropdownMenuItem(value: 'cock', child: Text('Cock')), DropdownMenuItem(value: 'hen', child: Text('Hen'))],
                    onChanged: (v) => setState(() => _sex = v ?? ''),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  // Rebuilt when the hatch year fills it in.
                  child: KeyedSubtree(
                    key: ValueKey('age-$_age'),
                    child: DropdownButtonFormField<String>(
                      key: const Key('bird-age'),
                      initialValue: _age.isEmpty ? null : _age,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'YB / OB *'),
                      hint: const Text('Choose'),
                      items: const [DropdownMenuItem(value: 'YB', child: Text('YB · Young bird', overflow: TextOverflow.ellipsis)), DropdownMenuItem(value: 'OB', child: Text('OB · Old bird', overflow: TextOverflow.ellipsis))],
                      onChanged: (v) => setState(() {
                        _age = v ?? '';
                        _agePicked = true;
                      }),
                    ),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              TextField(
                key: const Key('bird-year'),
                controller: _year,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Hatch year'),
                onChanged: (text) {
                  final year = int.tryParse(text.trim());
                  if (_agePicked || year == null || year < 1990 || year > 2100) return;
                  setState(() => _age = year >= DateTime.now().year ? 'YB' : 'OB');
                },
              ),
            ]),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Bonded by',
            icon: Icons.contactless_outlined,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SegmentedButton<String>(
                segments: const [ButtonSegment(value: 'rfid', label: Text('RFID tag')), ButtonSegment(value: 'ring', label: Text('Ring only'))],
                selected: {_bond},
                onSelectionChanged: (s) => setState(() => _bond = s.first),
              ),
              if (_bond == 'rfid') ...[
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: TextField(key: const Key('bird-tag'), controller: _tag, decoration: const InputDecoration(labelText: 'RFID tag ID'))),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(tooltip: 'Read the tag with this phone', onPressed: _readTag, icon: const Icon(Icons.contactless)),
                ]),
              ] else
                const Padding(padding: EdgeInsets.only(top: 10), child: Text('A ring-only bird needs its sticker on every race entry.', style: TextStyle(color: AvColors.muted))),
            ]),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: 'Photo',
            subtitle: b == null ? 'Required: a clear photo of the bird.' : 'Take a new one only to replace the photo.',
            icon: Icons.photo_camera_outlined,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (_photo != null) const Padding(padding: EdgeInsets.only(bottom: 8), child: Note('Photo ready.', kind: NoteKind.ok)),
              Row(children: [
                Expanded(child: OutlinedButton.icon(onPressed: () => _takePhoto(ImageSource.camera), icon: const Icon(Icons.photo_camera), label: const Text('Camera'))),
                const SizedBox(width: 8),
                Expanded(child: OutlinedButton.icon(onPressed: () => _takePhoto(ImageSource.gallery), icon: const Icon(Icons.photo_library), label: const Text('Gallery'))),
              ]),
            ]),
          ),
          const SizedBox(height: 16),
          MainButton(label: b == null ? 'Bond bird' : 'Save bird', icon: Icons.check, busy: _saving, onPressed: _save),
          const SizedBox(height: 30),
        ]),
      );
}
