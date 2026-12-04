import 'package:avilonx/biometric.dart';
import 'package:avilonx/club_admin_logic.dart';
import 'package:avilonx/club_logic.dart';
import 'package:avilonx/coordinates.dart';
import 'package:avilonx/main.dart';
import 'package:avilonx/screens/login.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_platform_interface/types/auth_messages.dart';
import 'package:material_ui/material_ui.dart';

/// A phone with (or without) a fingerprint, answering yes or no.
class FakeAuth extends LocalAuthentication {
  FakeAuth({this.has = true, this.answer = true});
  final bool has;
  bool answer;
  int asked = 0;
  @override
  Future<bool> isDeviceSupported() async => has;
  @override
  Future<List<BiometricType>> getAvailableBiometrics() async => has ? [BiometricType.fingerprint] : [];
  @override
  Future<bool> authenticate({required String localizedReason, Iterable<AuthMessages> authMessages = const <AuthMessages>[], bool biometricOnly = false, bool sensitiveTransaction = true, bool persistAcrossBackgrounding = false}) async {
    asked++;
    return answer;
  }
}

void main() {
  group('Race day ranking', () {
    final race = {'id': 1, 'release_at_utc': '2026-12-02 00:00:00'};
    final entries = [
      {'id': 10, 'race_id': 1, 'member_id': 1, 'pigeon_ring': 'PH-1', 'distance_m': 120000},
      {'id': 11, 'race_id': 1, 'member_id': 2, 'pigeon_ring': 'PH-2', 'distance_m': 120000},
      {'id': 12, 'race_id': 1, 'member_id': 2, 'pigeon_ring': 'PH-3', 'distance_m': 120000},
      {'id': 13, 'race_id': 2, 'member_id': 2, 'pigeon_ring': 'OTHER', 'distance_m': 1000},
    ];
    final clocks = [
      {'race_entry_id': 10, 'received_at_utc': '2026-12-02 02:00:00', 'verification': 'provisional'}, // 1,000 m/min
      {'race_entry_id': 11, 'received_at_utc': '2026-12-02 01:40:00', 'verification': 'verified'}, // 1,200 m/min
      {'race_entry_id': 12, 'received_at_utc': '2026-12-02 01:30:00', 'verification': 'rejected'},
      {'race_entry_id': 13, 'received_at_utc': '2026-12-02 00:10:00', 'verification': 'provisional'},
    ];
    final members = [{'id': 1, 'full_name': 'Ana'}, {'id': 2, 'full_name': 'Ben'}];

    test('fastest first, rejected last and not ranked, other races left out', () {
      final list = rankArrivals(race: race, entries: entries, clocks: clocks, members: members);
      expect(list.map((a) => a.entry['pigeon_ring']), ['PH-2', 'PH-1', 'PH-3']);
      expect(list.map((a) => a.rank), [1, 2, null]);
      expect(list[0].speed, closeTo(1200, 0.001));
      expect(list[0].member?['full_name'], 'Ben');
      expect(list[1].flightSeconds, 7200);
    });
  });

  group('Club clocking: finding the pigeon', () {
    final open = [
      {'id': 1, 'race_id': 1, 'pigeon_ring': 'PH-1', 'barcode': '00012326', 'nfc_tag': '04A2B3C4'},
      {'id': 2, 'race_id': 2, 'pigeon_ring': 'PH-1', 'barcode': '00012426', 'nfc_tag': '04A2B3C5'},
      {'id': 3, 'race_id': 2, 'pigeon_ring': 'PH-9', 'barcode': null, 'nfc_tag': '04A2B3C4'},
    ];
    test('by NFC tag', () {
      expect(findByTag(open, '04:a2:b3:c5').entry?['id'], 2);
      expect(findByTag(open, '04A2B3C4').problem, contains('more than one open race'));
      expect(findByTag(open, '04A2B3C4', raceId: 2).entry?['id'], 3);
      expect(findByTag(open, 'DEADBEEF').problem, contains('not registered'));
      expect(findByTag(open, '12').problem, contains('not a valid'));
    });
    test('by sticker number or ring', () {
      expect(findByCode(open, '00012426').entry?['id'], 2);
      expect(findByCode(open, ' ph-9 ').entry?['id'], 3);
      expect(findByCode(open, 'PH-1').problem, contains('more than one open race'));
      expect(findByCode(open, 'PH-1', raceId: 1).entry?['id'], 1);
      expect(findByCode(open, 'NOPE').problem, contains('No pigeon'));
      expect(findByCode(open, '').problem, contains('Type or scan'));
    });
  });

  group('Fingerprint sign-in', () {
    setUp(() => FlutterSecureStorage.setMockInitialValues({}));

    test('on only after the fingerprint; unlock needs it again; off deletes it', () async {
      final auth = FakeAuth();
      final bio = BiometricLogin(auth: auth);
      expect(await bio.available(), isTrue);
      auth.answer = false;
      expect(await bio.enable('Ana', 'secret123'), isFalse, reason: 'a failed fingerprint keeps it off');
      expect(await bio.savedUsername(), isNull);
      auth.answer = true;
      expect(await bio.enable(' Ana ', 'secret123'), isTrue);
      expect(await bio.savedUsername(), 'ana');
      auth.answer = false;
      expect(await bio.unlock(), isNull, reason: 'no password without the fingerprint');
      auth.answer = true;
      expect(await bio.unlock(), ('ana', 'secret123'));
      await bio.disable();
      expect(await bio.savedUsername(), isNull);
    });

    test('a phone without fingerprint or face: not available', () async {
      expect(await BiometricLogin(auth: FakeAuth(has: false)).available(), isFalse);
    });

    testWidgets('the sign-in screen offers the fingerprint when it is on', (t) async {
      FlutterSecureStorage.setMockInitialValues({'avilonx.bio.username': 'ana', 'avilonx.bio.password': 'x'});
      final auth = FakeAuth(answer: false); // the member cancels the prompt
      await t.pumpWidget(MaterialApp(home: LoginScreen(onSignedIn: (u, p) async {}, biometric: BiometricLogin(auth: auth))));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('bio-sign-in')), findsOneWidget);
      expect(find.text('Sign in as ana with fingerprint or face'), findsOneWidget);
      expect(auth.asked, 1, reason: 'asks once straight away');
      expect(find.text('Username'), findsOneWidget, reason: 'the password form stays');
    });

    testWidgets('no fingerprint saved: password only', (t) async {
      await t.pumpWidget(MaterialApp(home: LoginScreen(onSignedIn: (u, p) async {}, biometric: BiometricLogin(auth: FakeAuth()))));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('bio-sign-in')), findsNothing);
    });
  });

  testWidgets('Super Admin: website only', (t) async {
    var back = false;
    await t.pumpWidget(MaterialApp(home: SuperAdminScreen(onBack: () => back = true)));
    expect(find.text('The Super Admin uses the website'), findsOneWidget);
    expect(find.text('Open the AvilonX website'), findsOneWidget);
    await t.tap(find.byKey(const Key('back-to-sign-in')));
    expect(back, isTrue);
  });

  testWidgets('Closed club: the reason and Sign out', (t) async {
    await t.pumpWidget(MaterialApp(home: ClubClosedScreen(club: 'JMB', reason: 'No credits', onSignedOut: () {})));
    expect(find.textContaining('No credits'), findsOneWidget);
    expect(find.text('Sign out'), findsOneWidget);
  });

  group('Club administration rules', () {
    test('release time: Philippine date and time to UTC and back', () {
      expect(phLocalToUtc('2026-12-05', '06:30'), '2026-12-04T22:30:00');
      expect(phLocalToUtc('2026-12-05', '25:00'), isNull);
      expect(phLocalToUtc('', '06:30'), isNull);
      expect(utcToPhParts('2026-12-04T22:30:00'), ('2026-12-05', '06:30'));
      expect(utcToPhParts('2026-12-04 22:30:00+00:00'), ('2026-12-05', '06:30'));
      expect(utcToPhParts(null), isNull);
    });

    test('race checks before saving', () {
      List<String> check({String name = 'Derby', int? point = 1, String open = '2026-12-01', String end = '2026-12-02', String status = 'draft', String? release, String lap = ''}) =>
          raceProblems(name: name, pointId: point, openDate: open, endDate: end, status: status, releaseAt: release, lap: lap);
      expect(check(), isEmpty);
      expect(check(name: ''), contains('Enter the race name.'));
      expect(check(point: null).single, contains('race point'));
      expect(check(end: '2026-11-30').single, contains('end date'));
      expect(check(status: 'open').single, contains('release date and time'));
      expect(check(status: 'open', release: '2026-12-01T00:00:00'), isEmpty);
      expect(check(lap: '100').single, contains('Lap'));
    });

    test('member checks and search', () {
      expect(memberProblems(fullName: 'Ana Cruz', loftName: 'Sky', latitude: '13.94', longitude: '121.16'), isEmpty);
      expect(memberProblems(fullName: 'Ana', loftName: 'Sky', latitude: '95', longitude: 'x').length, 2);
      final members = [
        {'full_name': 'Ana Cruz', 'loft_name': 'Sky Loft', 'member_no': '001', 'phone': '0917'},
        {'full_name': 'Ben Reyes', 'loft_name': 'Blue', 'member_no': '002', 'phone': null},
      ];
      expect(searchMembers(members, 'sky').single['full_name'], 'Ana Cruz');
      expect(searchMembers(members, '002').single['full_name'], 'Ben Reyes');
      expect(searchMembers(members, '').length, 2);
    });
  });

  test('Race points: degrees, minutes, seconds to decimal and back', () {
    expect(dmsToDecimal(positive: true, degrees: '12', minutes: '52', seconds: '46.27', latitude: true), closeTo(12.8795194, 1e-7));
    expect(dmsToDecimal(positive: false, degrees: '121', minutes: '26', seconds: '54', latitude: false), closeTo(-121.4483333, 1e-7));
    expect(dmsToDecimal(positive: true, degrees: '12', minutes: '60', seconds: '0', latitude: true), isNull);
    expect(dmsToDecimal(positive: true, degrees: '91', minutes: '0', seconds: '0', latitude: true), isNull);
    expect(dmsToDecimal(positive: true, degrees: '', minutes: '1', seconds: '0', latitude: true), isNull);
    final p = dmsParts(12.8795194);
    expect([p.positive, p.degrees, p.minutes, p.seconds], [true, 12, 52, '46.27']);
  });

  test('My coordinates: seconds to 2 decimals, best of many GPS readings', () {
    expect(dmsText(12.879519, latitude: true), 'N 12°52\'46.27"');
    expect(dmsText(121.448333, latitude: false), 'E 121°26\'54.00"');
    expect(dmsText(-0.5, latitude: true), 'S 0°30\'00.00"');
    expect(dmsText(null, latitude: true), '—');
    final fix = bestFix(const [Fix(13.0, 121.0, 5), Fix(13.0002, 121.0002, 5), Fix(14.0, 122.0, 80)])!;
    expect(fix.readings, 2);
    expect(fix.latitude, closeTo(13.0001, 1e-9));
    expect(fix.accuracy, 5);
  });

  test('race point: a warning when the race has a release time or pigeons, none for a new race', () {
    expect(pointChangeWarning({'id': 1, 'release_at_utc': '2026-12-07T01:00:00'}), contains('distance of every bird is recalculated'));
    expect(pointChangeWarning({'id': 2, 'release_at_utc': null}), contains('distance of every bird is recalculated'));
    expect(pointChangeWarning(null), isNull);
  });
}
