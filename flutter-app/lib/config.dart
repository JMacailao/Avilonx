// AvilonX PHP + MySQL: the app talks to the AvilonX server (the same server as
// the website, api/index.php): www.avilonx.site, unless another address was set
// with "Change server" on the sign-in screen.
import 'package:shared_preferences/shared_preferences.dart';

class Server {
  static const _key = 'avilonx.server';
  /// The AvilonX website, used when no other address was set.
  static const defaultBase = 'https://www.avilonx.site';
  static String _base = defaultBase;

  /// The website address, e.g. https://avilonx.example.com or http://192.168.1.10/avilonx.
  static String get base => _base;
  static bool get isSet => _base.isNotEmpty;

  static Future<void> load() async {
    final saved = (await SharedPreferences.getInstance()).getString(_key) ?? '';
    _base = saved.isEmpty ? defaultBase : saved;
  }

  /// Cleans and keeps the address ("192.168.1.10/avilonx" → "http://192.168.1.10/avilonx").
  /// An empty address goes back to www.avilonx.site.
  static Future<void> save(String address) async {
    final cleaned = clean(address);
    _base = cleaned.isEmpty ? defaultBase : cleaned;
    final prefs = await SharedPreferences.getInstance();
    _base == defaultBase ? await prefs.remove(_key) : await prefs.setString(_key, _base);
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
