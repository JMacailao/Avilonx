// Club → Team accounts (club administrator): administrator and staff logins.
// Add one, turn it off or on, change its username or password.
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
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = errorText(error));
    }
  }

  Future<void> _edit([Map<String, dynamic>? user]) async {
    final name = TextEditingController(text: '${user?['username'] ?? ''}'), pass = TextEditingController();
    var role = 'staff';
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.viewInsetsOf(context).bottom + 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(user == null ? 'New team account' : 'Change ${user['username']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            TextField(controller: name, autocorrect: false, decoration: const InputDecoration(labelText: 'Username')),
            const SizedBox(height: 10),
            TextField(controller: pass, obscureText: true, decoration: InputDecoration(labelText: user == null ? 'Password (8+ characters)' : 'New password (empty = keep it)')),
            if (user == null) ...[
              const SizedBox(height: 10),
              SegmentedButton<String>(
                segments: const [ButtonSegment(value: 'staff', label: Text('Staff')), ButtonSegment(value: 'admin', label: Text('Administrator'))],
                selected: {role},
                onSelectionChanged: (s) => setSheet(() => role = s.first),
              ),
            ],
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () async {
                if (pass.text.isNotEmpty && pass.text.length < 8) return showMessage(context, 'Choose a password with at least 8 characters.', error: true);
                try {
                  if (user == null) {
                    await Api.createTeam(name.text, pass.text, role);
                  } else {
                    final newName = name.text.trim().toLowerCase();
                    await Api.updateCredentials('${user['id']}', username: newName == user['username'] ? null : newName, password: pass.text.isEmpty ? null : pass.text);
                  }
                  if (context.mounted) Navigator.pop(context, true);
                } catch (error) {
                  if (context.mounted) showMessage(context, errorText(error), error: true);
                }
              },
              child: Text(user == null ? 'Create account' : 'Save'),
            ),
          ]),
        ),
      ),
    );
    if (ok == true) _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        floatingActionButton: FloatingActionButton.extended(onPressed: () => _edit(), icon: const Icon(Icons.person_add), label: const Text('New account')),
        body: RefreshIndicator(
          onRefresh: _load,
          child: ListView(padding: EdgeInsets.zero, children: [
            AvHeader(title: 'Team accounts', club: widget.club, subtitle: 'Administrators and staff', pigeon: 'pigeon-side'),
            if (_error != null) Padding(padding: const EdgeInsets.all(16), child: Note(_error!, kind: NoteKind.bad)),
            for (final u in _team)
              ListTile(
                leading: Icon(u['role'] == 'admin' ? Icons.admin_panel_settings_outlined : Icons.badge_outlined, color: AvColors.blueDeep),
                title: Text('${u['username']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(u['role'] == 'admin' ? 'Administrator' : 'Staff'),
                onTap: () => _edit(u),
                trailing: u['id'] == widget.profile.id
                    ? const Pill('You')
                    : Switch(
                        value: u['is_active'] != false,
                        onChanged: (v) async {
                          try {
                            await Api.setTeamActive('${u['id']}', v);
                            _load();
                          } catch (error) {
                            if (context.mounted) showMessage(context, errorText(error), error: true);
                          }
                        },
                      ),
              ),
            const SizedBox(height: 90),
          ]),
        ),
      );
}
