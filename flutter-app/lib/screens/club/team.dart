// Club → Team accounts (club administrator): administrators and staff of the
// club. Add an account, switch one Off (it is signed out at once), change a
// username or password (the account is then signed out everywhere).
import 'package:material_ui/material_ui.dart';

import '../../api.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

class TeamScreen extends StatefulWidget {
  const TeamScreen({super.key, required this.profile, this.club});
  final Profile profile;
  final String? club;

  @override
  State<TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends State<TeamScreen> {
  List<Map<String, dynamic>> _team = [];
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final t = await Api.team(widget.profile.clubId);
      if (mounted) {
        setState(() {
          _team = t;
          _error = null;
          _loading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = errorText(error);
          _loading = false;
        });
      }
    }
  }

  Future<void> _do(Future<void> Function() action, String done) async {
    try {
      await action();
      if (mounted) showMessage(context, done);
    } catch (error) {
      if (mounted) showMessage(context, errorText(error), error: true);
    }
    _load();
  }

  /// The add / edit form. [user] null: a new account.
  Future<void> _edit([Map<String, dynamic>? user]) async {
    final name = TextEditingController(text: '${user?['username'] ?? ''}'), pass = TextEditingController();
    var role = 'staff';
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, set) => AlertDialog(
          title: Text(user == null ? 'Add team account' : 'Change ${user['username']}'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(key: const Key('team-username'), controller: name, autocorrect: false, decoration: const InputDecoration(labelText: 'Username', helperText: '3–32 letters, numbers, dots, hyphens')),
              const SizedBox(height: 10),
              TextField(
                key: const Key('team-password'),
                controller: pass,
                obscureText: true,
                decoration: InputDecoration(labelText: user == null ? 'Password (8 or more characters)' : 'New password (empty: keep it)'),
              ),
              if (user == null) ...[
                const SizedBox(height: 14),
                SegmentedButton<String>(
                  segments: const [ButtonSegment(value: 'staff', label: Text('Staff')), ButtonSegment(value: 'admin', label: Text('Administrator'))],
                  selected: {role},
                  onSelectionChanged: (v) => set(() => role = v.first),
                ),
                const SizedBox(height: 6),
                const Text('Staff: members, races, entries, clocking. Administrator: also team accounts, billing and club settings.',
                    style: TextStyle(color: AvColors.muted, fontSize: 12.5)),
              ] else
                const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: Text('A new password signs this account out on every phone and computer.', style: TextStyle(color: AvColors.muted, fontSize: 12.5)),
                ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            TextButton(key: const Key('team-save'), onPressed: () => Navigator.pop(context, true), child: Text(user == null ? 'Create' : 'Save')),
          ],
        ),
      ),
    );
    if (saved != true) return;
    final username = name.text.trim().toLowerCase(), password = pass.text;
    if (user == null) {
      _do(() => Api.createTeam(username, password, role), 'Account $username created.');
    } else {
      final newName = username == user['username'] ? null : username;
      if (newName == null && password.isEmpty) return;
      _do(() => Api.updateCredentials('${user['id']}', username: newName, password: password.isEmpty ? null : password), 'Account saved.');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        floatingActionButton: FloatingActionButton.extended(
          key: const Key('team-add'),
          onPressed: () => _edit(),
          icon: const Icon(Icons.person_add_alt_1),
          label: const Text('Add account'),
        ),
        body: RefreshIndicator(
          onRefresh: _load,
          child: ListView(padding: EdgeInsets.zero, children: [
            AvHeader(title: 'Team accounts', club: widget.club, subtitle: '${_team.length} accounts', pigeon: 'pigeon-side'),
            if (_loading) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator())),
            if (_error != null) Padding(padding: const EdgeInsets.all(16), child: Note(_error!, kind: NoteKind.bad)),
            for (final u in _team)
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: AvColors.blueLight,
                  child: Icon(u['role'] == 'admin' ? Icons.admin_panel_settings_outlined : Icons.badge_outlined, color: AvColors.blue),
                ),
                title: Text('${u['username']}', style: TextStyle(fontWeight: FontWeight.w800, color: u['is_active'] == false ? AvColors.muted : null)),
                subtitle: Text('${u['role'] == 'admin' ? 'Administrator' : 'Staff'}${u['is_active'] == false ? ' · Off' : ''}${u['id'] == widget.profile.id ? ' · you' : ''}'),
                onTap: () => _edit(u),
                trailing: Switch(
                  value: u['is_active'] != false,
                  onChanged: u['id'] == widget.profile.id
                      ? null
                      : (on) => _do(() => Api.setTeamActive('${u['id']}', on), on ? '${u['username']} can sign in again.' : '${u['username']} is Off and signed out.'),
                ),
              ),
            const SizedBox(height: 90),
          ]),
        ),
      );
}
