// Every call the app makes to the AvilonX server (api/index.php), the same
// functions and tables the website uses (so the server's rules apply exactly as
// on the website). The sign-in is kept as the server's session cookie.
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'config.dart';

/// An answer from the server that is an error ({error: {message, code}}).
class ApiException implements Exception {
  ApiException(this.message, [this.code = '']);
  final String message;
  final String code;

  /// No answer from the server (no signal, or the server is down): a clocking can
  /// be kept on the phone and sent later (offline_queue.dart).
  bool get isOffline => code == 'offline';
  @override
  String toString() => message;
}

const offlineMessage = 'Cannot reach the AvilonX server. Check the connection and the server address, then try again.';

/// A message people can read, from any server or network error.
String errorText(Object error) {
  if (error is ApiException) {
    return RegExp(r'invalid login|invalid_credentials', caseSensitive: false).hasMatch('${error.message} ${error.code}')
        ? 'Wrong username or password.'
        : error.message;
  }
  final text = error.toString();
  if (RegExp(r'SocketException|Failed host lookup|ClientException|TimeoutException|HandshakeException', caseSensitive: false).hasMatch(text)) {
    return 'Cannot reach the AvilonX server. Check the connection and the server address, then try again.';
  }
  return text.replaceFirst(RegExp(r'^Exception: '), '');
}

/// The connection to the AvilonX server: JSON posts with the session cookie.
class Backend {
  static const _cookieKey = 'avilonx.session';
  static const _store = FlutterSecureStorage();
  static String? _cookie;
  static bool _loaded = false;
  static final _signedOut = StreamController<void>.broadcast();

  /// Fires when the server no longer knows the session (signed out elsewhere, password changed).
  static Stream<void> get signedOut => _signedOut.stream;

  static Future<void> _loadCookie() async {
    if (_loaded) return;
    _loaded = true;
    try {
      _cookie = await _store.read(key: _cookieKey);
    } catch (_) {/* no secure storage (tests) */}
  }

  static Future<void> _saveCookie(String? value) async {
    _cookie = value;
    try {
      value == null ? await _store.delete(key: _cookieKey) : await _store.write(key: _cookieKey, value: value);
    } catch (_) {/* no secure storage (tests) */}
  }

  /// Replaced in tests.
  static http.Client? client;

  /// The server's clock: this phone's clock plus the difference seen in the last
  /// answer (its Date header), and when that answer came (server time).
  static Duration serverOffset = Duration.zero;
  static DateTime? lastContactAt;
  static const _offsetKey = 'avilonx.serverOffsetMs', _contactKey = 'avilonx.lastContactAt';

  static void _noteServerTime(String? date) {
    final at = date == null ? null : _parseHttpDate(date);
    if (at == null) return;
    // The Date header has whole seconds: keep the phone's time when it is within a second.
    final diff = at.difference(DateTime.now().toUtc());
    serverOffset = diff.inMilliseconds.abs() < 1000 ? Duration.zero : diff;
    lastContactAt = at;
    SharedPreferences.getInstance().then((p) {
      p.setInt(_offsetKey, serverOffset.inMilliseconds);
      p.setString(_contactKey, at.toIso8601String());
    }).catchError((_) {});
  }

  /// The server time now (by this phone's clock and the last difference seen).
  static Future<DateTime> serverNow() async {
    if (lastContactAt == null) {
      try {
        final p = await SharedPreferences.getInstance();
        serverOffset = Duration(milliseconds: p.getInt(_offsetKey) ?? 0);
        lastContactAt = DateTime.tryParse(p.getString(_contactKey) ?? '');
      } catch (_) {}
    }
    return DateTime.now().toUtc().add(serverOffset);
  }

  static DateTime? _parseHttpDate(String text) {
    // "Wed, 09 Dec 2026 03:04:05 GMT"
    final m = RegExp(r'(\d{1,2}) (\w{3}) (\d{4}) (\d\d):(\d\d):(\d\d)').firstMatch(text);
    if (m == null) return null;
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final month = months.indexOf(m[2]!) + 1;
    if (month == 0) return null;
    return DateTime.utc(int.parse(m[3]!), month, int.parse(m[1]!), int.parse(m[4]!), int.parse(m[5]!), int.parse(m[6]!));
  }

  /// POST `api/index.php?r=ROUTE`; the answer's data, or an ApiException.
  static Future<dynamic> call(String route, [Map<String, dynamic>? body]) async {
    if (!Server.isSet) throw ApiException('Enter the AvilonX server address first.');
    await _loadCookie();
    final uri = Uri.parse('${Server.base}/api/index.php?r=${Uri.encodeComponent(route)}');
    final http.Response response;
    try {
      final headers = {'Content-Type': 'application/json', 'Accept': 'application/json', 'Cookie': ?_cookie};
      final text = jsonEncode(body ?? {});
      response = await (client != null ? client!.post(uri, headers: headers, body: text) : http.post(uri, headers: headers, body: text))
          .timeout(const Duration(seconds: 30));
    } catch (_) {
      throw ApiException(offlineMessage, 'offline');   // no signal, no server, timed out
    }
    _noteServerTime(response.headers['date']);
    final setCookie = response.headers['set-cookie'];
    final session = setCookie == null ? null : RegExp(r'avilonx_session=([^;,]*)').firstMatch(setCookie);
    if (session != null) await _saveCookie(session[1]!.isEmpty || session[1] == 'deleted' ? null : 'avilonx_session=${session[1]}');
    dynamic payload;
    try {
      payload = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      if (response.statusCode >= 500) throw ApiException(offlineMessage, 'offline');   // server down (gateway page)
      throw ApiException(response.statusCode == 404
          ? 'No AvilonX server at ${Server.base}. Check the server address.'
          : 'Server error (${response.statusCode}).');
    }
    if (payload is Map && payload['error'] != null) {
      final e = payload['error'];
      final error = ApiException('${e is Map ? e['message'] : e}', '${e is Map ? e['code'] ?? '' : ''}');
      if (response.statusCode == 401 && _cookie != null) {
        await _saveCookie(null);
        _signedOut.add(null);
      }
      throw error;
    }
    if (response.statusCode >= 400) throw ApiException('Server error (${response.statusCode}).');
    return payload is Map ? payload['data'] : payload;
  }

  static Future<dynamic> rpc(String name, [Map<String, dynamic>? params]) => call('rpc/$name', params);

  /// A table read, with the same filters as the website (eq, in), order and limit.
  static Future<List<Map<String, dynamic>>> select(String table, String columns,
      {List<List<dynamic>> filters = const [], List<List<dynamic>> order = const [], int? limit}) async {
    final data = await call('query', {'table': table, 'op': 'select', 'columns': columns, 'filters': filters, 'order': order, 'limit': limit});
    return data is List ? data.map((r) => Map<String, dynamic>.from(r as Map)).toList() : [];
  }

  static Future<Map<String, dynamic>?> one(String table, String columns, List<List<dynamic>> filters) async {
    final list = await select(table, columns, filters: filters, limit: 1);
    return list.isEmpty ? null : list.first;
  }

  /// Saves a new row (the server's rules apply); returns it.
  static Future<Map<String, dynamic>> insert(String table, Map<String, dynamic> values) async {
    final data = await call('query', {'table': table, 'op': 'insert', 'values': values, 'returning': '*', 'single': 'single'});
    return data is Map ? Map<String, dynamic>.from(data) : {};
  }

  /// Changes the row with this id.
  static Future<void> update(String table, Object id, Map<String, dynamic> values) =>
      call('query', {'table': table, 'op': 'update', 'values': values, 'filters': [['id', 'eq', id]]});

  /// Deletes the row with this id.
  static Future<void> delete(String table, Object id) => call('query', {'table': table, 'op': 'delete', 'filters': [['id', 'eq', id]]});

  /// Uploads a file (bird photo, receipt) to the server's file store.
  static Future<void> upload(String bucket, String path, List<int> bytes, String contentType) async {
    if (!Server.isSet) throw ApiException('Enter the AvilonX server address first.');
    await _loadCookie();
    final request = http.MultipartRequest('POST', Uri.parse('${Server.base}/api/index.php?r=${Uri.encodeComponent('storage/upload')}'))
      ..fields.addAll({'bucket': bucket, 'path': path, 'content_type': contentType, 'upsert': '0'})
      ..files.add(http.MultipartFile.fromBytes('file', bytes, filename: path.split('/').last));
    if (_cookie != null) request.headers['Cookie'] = _cookie!;
    final response = await http.Response.fromStream(await request.send().timeout(const Duration(seconds: 90)));
    dynamic payload;
    try {
      payload = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {
      throw ApiException('Upload failed (${response.statusCode}).');
    }
    if (payload is Map && payload['error'] != null) throw ApiException('${(payload['error'] as Map)['message']}');
  }

  /// A file's address (public files, e.g. payment QR codes).
  static String fileUrl(String bucket, String path) =>
      '${Server.base}/api/index.php?r=${Uri.encodeComponent('storage/file')}&bucket=${Uri.encodeComponent(bucket)}&path=${Uri.encodeComponent(path)}';

  static Future<void> forget() => _saveCookie(null);
}

class Profile {
  Profile({required this.id, required this.role, this.memberId, this.clubId, this.username = ''});
  final String id;
  final String role;
  final int? memberId;
  final int? clubId;
  final String username;
  bool get isMember => role == 'member';
  bool get isAdmin => role == 'admin';
  bool get isStaff => role == 'staff';
  /// Club administrator or staff: the club screens.
  bool get isClubTeam => isAdmin || isStaff;
  /// The Super Admin works only on the website.
  bool get isSuperAdmin => role == 'superadmin';

  static Profile fromRow(Map<String, dynamic> row) => Profile(
        id: row['id'] as String,
        role: (row['role'] ?? '') as String,
        memberId: (row['member_id'] as num?)?.toInt(),
        clubId: (row['club_id'] as num?)?.toInt(),
        username: (row['username'] ?? '') as String,
      );
}

class Api {
  // ---- Account --------------------------------------------------------------------
  static Future<void> signIn(String username, String password) async {
    await Backend.call('auth/login', {'username': username.trim().toLowerCase(), 'password': password});
  }

  static Future<void> signOut() async {
    try {
      await Backend.rpc('release_account_device', {'p_device_id': await deviceId()});
    } catch (_) {/* not set up, or offline */}
    try {
      await Backend.call('auth/logout');
    } catch (_) {/* offline: forgotten on this phone anyway */}
    await Backend.forget();
  }

  static Future<Profile?> profile() async {
    if (!Server.isSet) return null;
    final session = await Backend.call('auth/session');
    final id = session is Map ? (session['session'] as Map?)?['user']?['id'] : null;
    if (id == null) return null;
    final row = await Backend.one('app_profiles', 'id,role,member_id,club_id,username,is_active', [['id', 'eq', id]]);
    if (row == null || row['is_active'] == false) return null;
    return Profile.fromRow(row);
  }

  static Future<String?> clubName(int? clubId) async {
    if (clubId == null) return null;
    final row = await Backend.one('clubs', 'name', [['id', 'eq', clubId]]);
    return row?['name'] as String?;
  }

  /// Your own password: the current one is needed (a stolen session cannot take the account).
  static Future<void> changePassword(String password, String current) async {
    await Backend.call('auth/password', {'password': password, 'current_password': current});
  }

  // ---- One device per account (Club settings → One device per account) -----------
  static Future<String> deviceId() async {
    final prefs = await SharedPreferences.getInstance();
    var id = prefs.getString('avilonx.deviceId');
    if (id == null) {
      final r = Random.secure();
      id = 'app-${List.generate(16, (_) => r.nextInt(16).toRadixString(16)).join()}';
      await prefs.setString('avilonx.deviceId', id);
    }
    return id;
  }

  /// 'ok', or {'status':'other_device','device_label':...} when another device holds the account.
  static Future<Map<String, dynamic>> claimDevice({bool force = false}) async {
    try {
      final data = await Backend.rpc('claim_account_device', {'p_device_id': await deviceId(), 'p_device_label': 'AvilonX app on Android', 'p_force': force});
      return data is Map ? Map<String, dynamic>.from(data) : {'status': 'ok'};
    } catch (_) {
      return {'status': 'ok'}; // the setting is not set up: never block
    }
  }

  // ---- Member data ------------------------------------------------------------------
  /// The member's records in every club switched On (falls back to the first club).
  static Future<List<int>> myMemberIds(Profile p) async {
    try {
      final data = await Backend.rpc('current_member_ids');
      if (data is List) return data.map((e) => (e as num).toInt()).toList();
    } catch (_) {/* older server */}
    return p.memberId == null ? [] : [p.memberId!];
  }

  static Future<Map<String, dynamic>?> member(int id) =>
      Backend.one('members', 'id,member_no,full_name,loft_name,phone,address,club_id', [['id', 'eq', id]]);

  static const _raceColumns = 'id,name,club_id,release_location,status,release_at_utc,end_date,requires_show_up';

  static Future<List<Map<String, dynamic>>> openRaces() =>
      Backend.select('races', _raceColumns, filters: [['status', 'eq', 'open']], order: [['id', false]]);

  static Future<List<Map<String, dynamic>>> racesByIds(List<int> ids) async =>
      ids.isEmpty ? [] : Backend.select('races', _raceColumns, filters: [['id', 'in', ids]]);

  static Future<List<Map<String, dynamic>>> entries(List<int> memberIds) async => memberIds.isEmpty
      ? []
      : Backend.select('race_entries', 'id,race_id,member_id,pigeon_ring,distance_m,remarks', filters: [['member_id', 'in', memberIds]]);

  static Future<List<Map<String, dynamic>>> clocks(List<int> entryIds) async => entryIds.isEmpty
      ? []
      : Backend.select('clock_events', 'id,race_entry_id,pigeon_ring,received_at_utc,source,verification',
          filters: [['race_entry_id', 'in', entryIds]], order: [['received_at_utc', false]]);

  // ---- Clocking -----------------------------------------------------------------------
  /// Sticker: the server finds the race from the sticker.
  /// scannedAt / syncedAt: a scan kept on the phone with no signal (offline_queue.dart).
  static Future<Map<String, dynamic>> clockSticker(String code, {int? raceId, DateTime? scannedAt, DateTime? syncedAt}) async =>
      Map<String, dynamic>.from(await Backend.rpc('submit_member_sticker_clock', {
        'p_code': code.trim(),
        'p_race_id': ?raceId,
        'p_scanned_at': ?scannedAt?.toUtc().toIso8601String(),
        'p_synced_at': ?syncedAt?.toUtc().toIso8601String(),
      }) as Map);

  /// Check sticker: a code that matched nothing, saved for one of the member's birds
  /// at the time it was sent; the club checks the sticker, then accepts it.
  static Future<Map<String, dynamic>> saveCheckSticker(int logId, int entryId) async =>
      Map<String, dynamic>.from(await Backend.rpc('submit_member_check_sticker', {'p_log_id': logId, 'p_entry_id': entryId}) as Map);

  /// NFC tag (from the phone's NFC or a reader).
  static Future<Map<String, dynamic>> clockTag(String uid, {int? raceId, DateTime? scannedAt, DateTime? syncedAt}) async =>
      Map<String, dynamic>.from(await Backend.rpc('submit_member_nfc_clock', {
        'p_tag': uid,
        'p_race_id': raceId,
        'p_scanned_at': ?scannedAt?.toUtc().toIso8601String(),
        'p_synced_at': ?syncedAt?.toUtc().toIso8601String(),
      }) as Map);

  /// Every sticker code this member sent and NFC tag they tapped, clocked or not.
  static Future<List<Map<String, dynamic>>> stickerLog() =>
      Backend.select('member_sticker_log', '*', order: [['created_at', false]], limit: 500);

  // ---- Club (administrator and staff) ---------------------------------------------
  /// Closed by the Super Admin: {is_closed, closed_reason, club_name}.
  static Future<Map<String, dynamic>> clubAccountStatus() async {
    try {
      final data = await Backend.rpc('club_account_status');
      return data is Map ? Map<String, dynamic>.from(data) : {'is_closed': false};
    } catch (_) {
      return {'is_closed': false};
    }
  }

  /// The club's entries in the given races (the server shows only this club's).
  static Future<List<Map<String, dynamic>>> raceEntries(List<int> raceIds) async => raceIds.isEmpty
      ? []
      : Backend.select('race_entries', 'id,race_id,member_id,pigeon_ring,barcode,nfc_tag,distance_m,remarks', filters: [['race_id', 'in', raceIds]]);

  static Future<List<Map<String, dynamic>>> clubMembers() =>
      Backend.select('members', 'id,member_no,full_name,loft_name,phone', order: [['full_name', true]]);

  /// Clock a pigeon for a member (admin_record_clock): server time, provisional.
  static Future<Map<String, dynamic>> adminRecordClock(int entryId) async =>
      Map<String, dynamic>.from(await Backend.rpc('admin_record_clock', {'p_entry_id': entryId}) as Map);

  // ---- Club administration (the same tables and functions as the website) ----------
  static Future<List<Map<String, dynamic>>> clubRaces() => Backend.select('races', '*', order: [['id', false]]);
  static Future<List<Map<String, dynamic>>> racePoints() => Backend.select('race_points', '*', order: [['location', true]]);
  static Future<List<Map<String, dynamic>>> membersFull() => Backend.select('members', '*', order: [['full_name', true]]);
  static Future<List<Map<String, dynamic>>> memberLogins() =>
      Backend.select('app_profiles', 'id,username,member_id,role,is_active', filters: [['role', 'eq', 'member']]);
  static Future<List<Map<String, dynamic>>> bondedBirds() =>
      Backend.select('pigeons', 'id,member_id,ring_number,bird_name,color,bond_type,nfc_tag,status', filters: [['status', 'eq', 'active']], order: [['ring_number', true]]);
  static Future<List<Map<String, dynamic>>> entriesOfRace(int raceId) =>
      Backend.select('race_entries', '*', filters: [['race_id', 'eq', raceId]], order: [['id', false]]);
  static Future<List<Map<String, dynamic>>> clocksOfEntries(List<int> entryIds) async => entryIds.isEmpty
      ? []
      : Backend.select('clock_events', '*', filters: [['race_entry_id', 'in', entryIds]]);

  static Future<Map<String, dynamic>> saveMember(int? id, Map<String, dynamic> values) async {
    if (id == null) return Backend.insert('members', values);
    await Backend.update('members', id, values);
    return {'id': id, ...values};
  }

  static Future<void> createMemberLogin(int memberId, String username, String password) =>
      Backend.rpc('admin_create_member_account', {'p_member_id': memberId, 'p_username': username.trim().toLowerCase(), 'p_password': password});
  static Future<void> setMemberPassword(int memberId, String password) =>
      Backend.rpc('admin_set_member_password', {'p_member_id': memberId, 'p_password': password});

  static Future<void> saveRace(int? id, Map<String, dynamic> values) async =>
      id == null ? await Backend.insert('races', values) : await Backend.update('races', id, values);
  /// A race with pigeons can be deleted only 6 months after its race day (the server checks).
  static Future<dynamic> deleteRace(int id) => Backend.rpc('admin_delete_race', {'p_race_id': id});

  static Future<Map<String, dynamic>> addEntry(Map<String, dynamic> values) => Backend.insert('race_entries', values);
  static Future<void> deleteEntry(int id) => Backend.delete('race_entries', id);

  /// Show up: the pigeon's tag tapped at the club verifies its clocking.
  static Future<Map<String, dynamic>> showUpTap(String uid, int? raceId) async =>
      Map<String, dynamic>.from(await Backend.rpc('admin_show_up_tap', {'p_tag': uid, 'p_race_id': raceId}) as Map);

  static Future<Map<String, dynamic>?> creditStatus() async {
    try {
      final data = await Backend.rpc('club_credit_status');
      return data is Map ? Map<String, dynamic>.from(data) : null;
    } catch (_) {
      return null;
    }
  }

  /// A one-time link that opens a website page in the phone's browser, already signed in (2 minutes).
  static Future<String> loginLink(String page) async => '${((await Backend.rpc('app_login_link', {'p_target': page})) as Map)['url']}';

  // ---- Club administration, round 2 -----------------------------------------------
  static Future<List<Map<String, dynamic>>> allBirds() => Backend.select('pigeons', '*', order: [['ring_number', true]]);
  static Future<void> saveBird(int? id, Map<String, dynamic> values) async =>
      id == null ? await Backend.insert('pigeons', values) : await Backend.update('pigeons', id, values);
  static Future<void> uploadBirdPhoto(String path, List<int> jpeg) => Backend.upload('pigeon-photos', path, jpeg, 'image/jpeg');

  static Future<void> saveRacePoint(int? id, Map<String, dynamic> values) async =>
      id == null ? await Backend.insert('race_points', values) : await Backend.update('race_points', id, values);
  static Future<void> deleteRacePoint(int id) => Backend.delete('race_points', id);

  static Future<List<Map<String, dynamic>>> clocksOfRaceEntries(List<int> ids) => clocksOfEntries(ids);

  static Future<List<Map<String, dynamic>>> team(int? clubId) =>
      Backend.select('app_profiles', 'id,username,role,is_active', filters: [['club_id', 'eq', clubId], ['role', 'in', ['admin', 'staff']]], order: [['username', true]]);
  static Future<void> createTeam(String username, String password, String role) =>
      Backend.rpc('admin_create_team_account', {'p_username': username.trim().toLowerCase(), 'p_password': password, 'p_role': role});
  static Future<void> setTeamActive(String userId, bool active) => Backend.rpc('admin_set_team_active', {'p_user_id': userId, 'p_active': active});
  static Future<void> updateCredentials(String userId, {String? username, String? password}) =>
      Backend.rpc('admin_update_user_credentials', {'p_user_id': userId, 'p_username': username, 'p_password': password});

  static Future<Map<String, dynamic>?> myClub(int? clubId) => Backend.one('clubs', '*', [['id', 'eq', clubId]]);
  static Future<void> setStickerRule(String rule) => Backend.rpc('admin_update_club_settings', {'p_rfid_entry_sticker': rule});
  static Future<void> setSingleDevice(bool on) => Backend.rpc('admin_set_single_device', {'p_on': on});
  /// Offline clocking: the scan time of a scan kept on the phone with no signal is used.
  static Future<void> setOfflineClock(bool on) => Backend.rpc('admin_set_offline_clock', {'p_on': on});
  static Future<void> setChatClocking(bool on) => Backend.rpc('admin_set_chat_clocking', {'p_on': on});

  static Future<List<Map<String, dynamic>>> remarks() => Backend.select('entry_remark_options', '*', order: [['sort_order', true], ['label', true]]);
  static Future<void> addRemark(String label, int order) => Backend.insert('entry_remark_options', {'label': label.trim(), 'sort_order': order});
  static Future<void> updateRemark(int id, Map<String, dynamic> values) => Backend.update('entry_remark_options', id, values);
  static Future<void> deleteRemark(int id) => Backend.delete('entry_remark_options', id);

  static Future<List<Map<String, dynamic>>> history() => Backend.select('audit_log', '*', order: [['changed_at', false]], limit: 200);

  static Future<List<Map<String, dynamic>>> readers() async {
    final data = await Backend.rpc('admin_list_rfid_devices');
    return data is List ? data.map((e) => Map<String, dynamic>.from(e as Map)).toList() : [];
  }

  static Future<List<Map<String, dynamic>>> paymentMethods() =>
      Backend.select('payment_methods', '*', filters: [['is_active', 'eq', true]], order: [['sort_order', true], ['id', true]]);
  static Future<List<Map<String, dynamic>>> creditRequests() => Backend.select('credit_purchases', '*', order: [['requested_at', false]], limit: 50);
  static Future<List<Map<String, dynamic>>> creditLedger() => Backend.select('credit_ledger', '*', order: [['created_at', false]], limit: 100);
  static Future<void> requestCredits(int credits, String method, String reference, String note, String? receiptPath) => Backend.rpc('club_request_credits',
      {'p_credits': credits, 'p_method': method, 'p_reference': reference, 'p_note': note, 'p_receipt_path': receiptPath});
  static Future<void> cancelCreditRequest(int id) => Backend.rpc('club_cancel_credit_request', {'p_id': id});
  static Future<void> uploadReceipt(String path, List<int> bytes, String type) => Backend.upload('credit-receipts', path, bytes, type);

  // ---- Public results ----------------------------------------------------------------
  static Future<List<Map<String, dynamic>>> resultClubs() async =>
      List<Map<String, dynamic>>.from(await Backend.rpc('public_result_clubs') as List);

  /// The latest released races of every club, newest first (public results pick a race).
  static Future<List<Map<String, dynamic>>> latestRaces() async =>
      List<Map<String, dynamic>>.from(await Backend.rpc('public_latest_races') as List);

  static Future<List<Map<String, dynamic>>> results(int clubId, String date, [Map<String, dynamic> filters = const {}]) async =>
      List<Map<String, dynamic>>.from(await Backend.rpc('public_race_results', {'p_club_id': clubId, 'p_race_date': date, ...filters}) as List);
  /// The choices for the results filters on a club's race day.
  static Future<Map<String, dynamic>> resultFilters(int clubId, String date) async =>
      Map<String, dynamic>.from(await Backend.rpc('public_result_filters', {'p_club_id': clubId, 'p_race_date': date}) as Map);

  // ---- My clubs ----------------------------------------------------------------------
  static Future<Map<String, dynamic>> myClubs() async => Map<String, dynamic>.from(await Backend.rpc('member_my_clubs') as Map);

  static Future<void> setClubOn(int clubId, bool on) => Backend.rpc('member_set_club_on', {'p_club_id': clubId, 'p_on': on});
  /// Every club, to ask to join one (the public results list).
  static Future<List<Map<String, dynamic>>> allClubs() => resultClubs();
  static Future<void> joinClub(int clubId, String loftName, String message, {int? claimMemberId}) =>
      Backend.rpc('member_join_club', {'p_club_id': clubId, 'p_loft_name': loftName.trim(), 'p_message': message.trim(), 'p_claim_member_id': ?claimMemberId});
  /// "This is me": the club's records with my name (name, Member ID, loft, has_account).
  static Future<List<Map<String, dynamic>>> joinCheck(int clubId) async =>
      [for (final m in ((await Backend.rpc('member_join_check', {'p_club_id': clubId}) as Map?)?['matches'] as List? ?? const [])) Map<String, dynamic>.from(m as Map)];
  /// Races of all my clubs, with my birds, "also in" and same-day races.
  static Future<Map<String, dynamic>> racesAll() async => Map<String, dynamic>.from(await Backend.rpc('member_races_all') as Map);
  static Future<void> cancelJoin(int requestId) => Backend.rpc('member_cancel_join', {'p_request_id': requestId});

  // ---- Member requests (club administrator) -------------------------------------------
  // Overall results: categories (entry code over laps) and their standings, computed by the server.
  static Future<List<Map<String, dynamic>>> overallCategories() async =>
      [for (final c in (await Backend.rpc('admin_overall_categories') as List? ?? const [])) Map<String, dynamic>.from(c as Map)];
  /// The birds come from the remark linked on Entry remarks (no entry code sent).
  static Future<Map<String, dynamic>> saveOverallCategory({int? id, required String name, required String kind, required List<Map<String, dynamic>> laps}) async =>
      Map<String, dynamic>.from(await Backend.rpc('admin_save_overall_category', {'p_id': id, 'p_name': name.trim(), 'p_kind': kind, 'p_laps': laps}) as Map);
  /// Entry remarks: link a remark to one more overall category (replace: take it from
  /// the remark it had), or unlink it from that category.
  static Future<void> linkRemarkOverall(int remarkId, int categoryId, {bool replace = false, bool unlink = false}) =>
      Backend.rpc('admin_link_remark_overall', {'p_remark_id': remarkId, 'p_category_id': categoryId, 'p_replace': replace, 'p_unlink': unlink});
  /// Race entries: the overall categories this race is a lap of.
  static Future<List<Map<String, dynamic>>> raceOverallLaps(int raceId) async =>
      [for (final c in (await Backend.rpc('admin_race_overall_laps', {'p_race_id': raceId}) as List? ?? const [])) Map<String, dynamic>.from(c as Map)];
  static Future<void> deleteOverallCategory(int id) => Backend.rpc('admin_delete_overall_category', {'p_id': id});
  /// A copy of a saved category (laps, type, remark), named "name copy 1", "copy 2" …
  static Future<Map<String, dynamic>> duplicateOverallCategory(int id) async =>
      Map<String, dynamic>.from(await Backend.rpc('admin_duplicate_overall_category', {'p_id': id}) as Map);
  static Future<List<Map<String, dynamic>>> memberOverallCategories() async =>
      [for (final c in (await Backend.rpc('member_overall_categories') as List? ?? const [])) Map<String, dynamic>.from(c as Map)];
  static Future<Map<String, dynamic>> memberOverallResults(int id) async => Map<String, dynamic>.from(await Backend.rpc('member_overall_results', {'p_id': id}) as Map);
  // ---- Check sticker (club) ----
  static Future<Map<String, dynamic>> checkStickerList(String status, String? date) async =>
      Map<String, dynamic>.from(await Backend.rpc('admin_check_sticker_list', {'p_status': status, 'p_date': date}) as Map);
  static Future<void> checkStickerDecide(List<int> ids, bool accept, String reason) =>
      Backend.rpc('admin_check_sticker_decide', {'p_ids': ids, 'p_accept': accept, 'p_reason': reason});
  static Future<void> setCheckSticker(bool on) => Backend.rpc('admin_set_check_sticker', {'p_on': on});
  static Future<int> checkStickerWaiting() async => ((await Backend.rpc('admin_check_sticker_waiting')) as num?)?.toInt() ?? 0;

  // ---- Shared entries ("Also join", api/lib/entry_shares.php) ----
  /// The other clubs of this member that take shared entries, with their races open for entries.
  static Future<List<Map<String, dynamic>>> shareTargets(int memberId) async =>
      [for (final t in (await Backend.rpc('admin_entry_share_targets', {'p_member_id': memberId}) as List? ?? const [])) Map<String, dynamic>.from(t as Map)];
  /// Send an entry to these races (the whole list: a waiting send left out is taken back).
  static Future<Map<String, dynamic>> shareSend(int entryId, List<int> raceIds) async =>
      Map<String, dynamic>.from(await Backend.rpc('admin_entry_share_send', {'p_entry_id': entryId, 'p_race_ids': raceIds}) as Map);
  /// The sends of a race's entries (the sending club).
  static Future<List<Map<String, dynamic>>> sharesOfRace(int raceId) async =>
      [for (final s in (await Backend.rpc('admin_entry_shares_sent', {'p_race_id': raceId}) as List? ?? const [])) Map<String, dynamic>.from(s as Map)];
  /// Entries other clubs sent here (the receiving club).
  static Future<Map<String, dynamic>> sharesList(String status) async =>
      Map<String, dynamic>.from(await Backend.rpc('admin_entry_shares_list', {'p_status': status}) as Map);
  static Future<Map<String, dynamic>> sharesDecide(List<int> ids, bool accept, String reason) async =>
      Map<String, dynamic>.from(await Backend.rpc('admin_entry_shares_decide', {'p_ids': ids, 'p_accept': accept, 'p_reason': reason}) as Map);
  static Future<int> sharesWaiting() async => ((await Backend.rpc('admin_entry_shares_waiting')) as num?)?.toInt() ?? 0;
  static Future<void> setSharedEntries(bool on) => Backend.rpc('admin_set_shared_entries', {'p_on': on});

  // ---- Member: Telegram clocking, loft readers ----
  static Future<Map<String, dynamic>> telegramStatus() async => Map<String, dynamic>.from(await Backend.rpc('member_telegram_status') as Map);
  static Future<String> telegramLink() async => '${((await Backend.rpc('member_telegram_link')) as Map)['url']}';
  static Future<void> telegramUnlink() => Backend.rpc('member_telegram_unlink');
  static Future<List<Map<String, dynamic>>> readerStatus() async =>
      [for (final r in (await Backend.rpc('member_reader_status') as List? ?? const [])) Map<String, dynamic>.from(r as Map)];

  static Future<Map<String, dynamic>> overallResults(int id) async => Map<String, dynamic>.from(await Backend.rpc('admin_overall_results', {'p_id': id}) as Map);
  static Future<Map<String, dynamic>> joinRequests() async => Map<String, dynamic>.from(await Backend.rpc('admin_join_requests') as Map);
  /// [linkMemberIds]: per request, an existing member to merge the account into (null: a new member).
  static Future<int> decideJoinRequests(List<int> ids, bool approve, List<String>? memberNos, [List<int?>? linkMemberIds]) async {
    final data = await Backend.rpc('admin_decide_join_requests', {'p_ids': ids, 'p_approve': approve, 'p_member_nos': memberNos, 'p_link_member_ids': linkMemberIds});
    return data is Map ? ((data['done'] as num?)?.toInt() ?? 0) : 0;
  }

  // ---- My birds (member) ------------------------------------------------------------------
  static Future<List<Map<String, dynamic>>> myBirds(List<int> memberIds) async => memberIds.isEmpty
      ? []
      : Backend.select('pigeons', '*', filters: [['member_id', 'in', memberIds]], order: [['status', true], ['ring_number', true]]);

  // ---- Email for password resets ----------------------------------------------------------
  static Future<Map<String, dynamic>> emailStatus() async => Map<String, dynamic>.from(await Backend.rpc('account_email_status') as Map);
  static Future<Map<String, dynamic>> setEmail(String? email) async =>
      Map<String, dynamic>.from(await Backend.rpc('account_set_email', {'p_email': (email ?? '').trim().isEmpty ? null : email!.trim()}) as Map);
  static Future<Map<String, dynamic>> sendEmailConfirmation() async =>
      Map<String, dynamic>.from(await Backend.call('functions/avilonx-password-reset', {'action': 'confirm'}) as Map);
}
