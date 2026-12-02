// AvilonX PHP + MySQL: the app talks to the club's own AvilonX server (the
// same server as the website, api/index.php). Its address is typed on the
// sign-in screen once and kept on the phone.
import 'package:shared_preferences/shared_preferences.dart';

class Server {
  static const _key = 'avilonx.server';
  static String _base = '';

  /// The website address, e.g. https://avilonx.example.com or http://192.168.1.10/avilonx.
  static String get base => _base;
  static bool get isSet => _base.isNotEmpty;

  static Future<void> load() async {
    _base = (await SharedPreferences.getInstance()).getString(_key) ?? '';
  }

  /// Cleans and keeps the address ("192.168.1.10/avilonx" → "http://192.168.1.10/avilonx").
  static Future<void> save(String address) async {
    _base = clean(address);
    await (await SharedPreferences.getInstance()).setString(_key, _base);
  }

  static String clean(String address) {
    var a = address.trim();
    if (a.isEmpty) return '';
    if (!RegExp(r'^https?://', caseSensitive: false).hasMatch(a)) a = 'http://$a';
    a = a.replaceFirst(RegExp(r'/+(index\.html?)?$'), '');
    return a.replaceFirst(RegExp(r'/api/index\.php.*$'), '');
  }
}

/// The website, for what the app does not cover (club admin tools).
String get websiteUrl => Server.base;
