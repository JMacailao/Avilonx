// Club → Members: every member of the club (search), add or edit a member, and
// their login (create it, change the password). Same rules as the website.
import 'package:material_ui/material_ui.dart';

import '../../api.dart';
import '../../club_admin_logic.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

class MembersScreen extends StatefulWidget {
  const MembersScreen({super.key, this.club});
  final String? club;

  @override
  State<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends State<MembersScreen> {
  List<Map<String, dynamic>> _members = [], _logins = [];
  String _query = '';
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([Api.membersFull(), Api.memberLogins()]);
      if (!mounted) return;
      setState(() {
        _members = results[0];
        _logins = results[1];
        _error = null;
      });
    } catch (error) {
      if (mounted) setState(() => _error = errorText(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Map<String, dynamic>? _loginOf(Map<String, dynamic> m) => _logins.where((l) => l['member_id'] == m['id']).firstOrNull;

  Future<void> _open([Map<String, dynamic>? member]) async {
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => MemberFormPage(member: member, login: member == null ? null : _loginOf(member))));
    if (changed == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final shown = searchMembers(_members, _query);
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add-member'),
        onPressed: () => _open(),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Add member'),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: EdgeInsets.zero, children: [
          AvHeader(title: 'Members', club: widget.club, subtitle: '${_members.length} members', pigeon: 'pigeon-side'),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: TextField(
              key: const Key('member-search'),
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search name, loft, Member ID or phone'),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          if (_error != null) Padding(padding: const EdgeInsets.all(16), child: Note(_error!, kind: NoteKind.bad)),
          if (_loading && _members.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator())),
          if (!_loading && shown.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Note(_members.isEmpty ? 'No members yet. Press Add member.' : 'No member matches the search.')),
          for (final m in shown)
            ListTile(
              key: Key('member-${m['id']}'),
              leading: CircleAvatar(
                backgroundColor: AvColors.blueLight,
                child: Text('${m['full_name'] ?? '?'}'.trim().isEmpty ? '?' : '${m['full_name']}'.trim()[0].toUpperCase(), style: const TextStyle(color: AvColors.blueDeep, fontWeight: FontWeight.w800)),
              ),
              title: Text('${m['full_name'] ?? '—'}', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('ID ${m['member_no'] ?? '—'} · ${m['loft_name'] ?? ''}${(m['phone'] ?? '') != '' ? ' · ${m['phone']}' : ''}'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                if (_loginOf(m) != null) const Tooltip(message: 'Has a login', child: Icon(Icons.key, size: 18, color: AvColors.ok)),
                if (m['paid'] == 1 || m['paid'] == true) const Padding(padding: EdgeInsets.only(left: 6), child: Pill('Paid', kind: NoteKind.ok)),
                const Icon(Icons.chevron_right),
              ]),
              onTap: () => _open(m),
            ),
          const SizedBox(height: 90),
        ]),
      ),
    );
  }
}

/// Add or edit one member; their login below (existing members only).
class MemberFormPage extends StatefulWidget {
  const MemberFormPage({super.key, this.member, this.login});
  final Map<String, dynamic>? member;
  final Map<String, dynamic>? login;

  @override
  State<MemberFormPage> createState() => _MemberFormPageState();
}

class _MemberFormPageState extends State<MemberFormPage> {
  late final Map<String, TextEditingController> _f = {
    for (final k in ['member_no', 'full_name', 'loft_name', 'address', 'phone', 'latitude', 'longitude']) k: TextEditingController(text: '${widget.member?[k] ?? ''}'),
  };
  late bool _paid = widget.member?['paid'] == 1 || widget.member?['paid'] == true;
  bool _saving = false;
  final _user = TextEditingController(), _pass = TextEditingController();

  @override
  void dispose() {
    for (final c in _f.values) {
      c.dispose();
    }
    _user.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final problems = memberProblems(fullName: _f['full_name']!.text, loftName: _f['loft_name']!.text, latitude: _f['latitude']!.text, longitude: _f['longitude']!.text);
    if (problems.isNotEmpty) return showMessage(context, problems.first, error: true);
    setState(() => _saving = true);
    String? opt(String k) => _f[k]!.text.trim().isEmpty ? null : _f[k]!.text.trim();
    final values = <String, dynamic>{
      'member_no': opt('member_no'), // empty: the next free number
      'full_name': _f['full_name']!.text.trim(),
      'loft_name': _f['loft_name']!.text.trim(),
      'address': opt('address'),
      'phone': opt('phone'),
      'paid': _paid ? 1 : 0,
      'latitude': double.parse(_f['latitude']!.text.trim()),
      'longitude': double.parse(_f['longitude']!.text.trim()),
    };
    try {
      await Api.saveMember((widget.member?['id'] as num?)?.toInt(), values);
      if (!mounted) return;
      showMessage(context, widget.member == null ? 'Member added.' : 'Member saved.');
      Navigator.pop(context, true);
    } catch (error) {
      if (mounted) showMessage(context, errorText(error), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _loginAction() async {
    final id = (widget.member!['id'] as num).toInt();
    if (_pass.text.length < 8) return showMessage(context, 'Choose a password with at least 8 characters.', error: true);
    try {
      if (widget.login == null) {
        if (_user.text.trim().length < 3) return showMessage(context, 'Enter a username (at least 3 letters or numbers).', error: true);
        await Api.createMemberLogin(id, _user.text, _pass.text);
        if (mounted) showMessage(context, 'Login created. Give the username and password to the member.');
      } else {
        await Api.setMemberPassword(id, _pass.text);
        if (mounted) showMessage(context, 'Password changed. The member signs in with the new one.');
      }
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) showMessage(context, errorText(error), error: true);
    }
  }

  Widget _field(String key, String label, {TextInputType? type, String? hint, bool required = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          key: Key('member-$key'),
          controller: _f[key],
          keyboardType: type,
          decoration: InputDecoration(labelText: required ? '$label *' : label, hintText: hint),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final editing = widget.member != null;
    return Scaffold(
      appBar: AppBar(title: Text(editing ? 'Edit member' : 'Add member')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        SectionCard(
          title: 'Member details',
          icon: Icons.person_outline,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _field('member_no', 'Member ID', hint: editing ? null : 'Leave empty for the next number'),
            _field('full_name', 'Full name', required: true),
            _field('loft_name', 'Loft name', required: true),
            _field('address', 'Address'),
            _field('phone', 'Phone', type: TextInputType.phone),
            SwitchListTile(
              key: const Key('member-paid'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Membership paid'),
              value: _paid,
              onChanged: (v) => setState(() => _paid = v),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Loft location',
          subtitle: 'Race distances are measured to this point. Decimal coordinates, e.g. 13.9411 and 121.1631.',
          icon: Icons.place_outlined,
          child: Column(children: [
            _field('latitude', 'Latitude', type: const TextInputType.numberWithOptions(decimal: true, signed: true), required: true),
            _field('longitude', 'Longitude', type: const TextInputType.numberWithOptions(decimal: true, signed: true), required: true),
          ]),
        ),
        const SizedBox(height: 16),
        MainButton(label: editing ? 'Save member' : 'Add member', icon: Icons.check, busy: _saving, onPressed: _save),
        if (editing) ...[
          const SizedBox(height: 20),
          SectionCard(
            title: widget.login == null ? 'Member login' : 'Login: ${widget.login!['username']}',
            subtitle: widget.login == null ? 'Create a username and password so the member can use the app and website.' : 'Set a new password for this member.',
            icon: Icons.key_outlined,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (widget.login == null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextField(key: const Key('login-user'), controller: _user, autocorrect: false, decoration: const InputDecoration(labelText: 'Username')),
                ),
              TextField(key: const Key('login-pass'), controller: _pass, obscureText: true, decoration: const InputDecoration(labelText: 'Password (8+ characters)')),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                key: const Key('login-save'),
                onPressed: _loginAction,
                icon: const Icon(Icons.key),
                label: Text(widget.login == null ? 'Create login' : 'Change password'),
              ),
            ]),
          ),
        ],
        const SizedBox(height: 30),
      ]),
    );
  }
}
