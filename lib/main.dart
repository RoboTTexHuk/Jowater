import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform, HttpHeaders, HttpClient;
import 'dart:math' as Math;

import 'package:appsflyer_sdk/appsflyer_sdk.dart' as af;
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show MethodChannel, SystemChrome, SystemUiOverlayStyle, DeviceOrientation, MethodCall;
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:http/http.dart' as http;
import 'package:jowater/waterpush.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz_zone;

import 'game.dart';

// Если у вас есть game.dart и он используется — верните импорт:
// import 'game.dart';

const String kLoadedEventLatchKey = "loaded_event_sent_once";
const String kStatBaseUrl = "https://getapp.ethinginceengly.click/stat";
const String kCachedFcmKey = "cached_fcm_token";

final Connectivity netLink = Connectivity();

class NetPipe {
  Future<bool> isOnline() async {
    final state = await netLink.checkConnectivity();
    return state != ConnectivityResult.none;
  }

  Future<void> postJson(String url, Map<String, dynamic> body) async {
    try {
      await http.post(
        Uri.parse(url),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode(body),
      );
    } catch (_) {}
  }
}

class DevicePassport {
  String? deviceId;
  String? sessionId = "mafia-one-off";
  String? platform;
  String? osVersion;
  String? appVersion;
  String? language;
  String? timezone;
  bool pushEnabled = true;

  Future<void> assemble() async {
    final info = DeviceInfoPlugin();
    if (Platform.isAndroid) {
      final a = await info.androidInfo;
      deviceId = a.id;
      platform = "android";
      osVersion = a.version.release;
    } else if (Platform.isIOS) {
      final i = await info.iosInfo;
      deviceId = i.identifierForVendor;
      platform = "ios";
      osVersion = i.systemVersion;
    }
    final pkg = await PackageInfo.fromPlatform();
    appVersion = pkg.version;
    language = Platform.localeName.split('_')[0];
    timezone = tz_zone.local.name;
    sessionId = "sitdown-${DateTime.now().millisecondsSinceEpoch}";
  }

  Map<String, dynamic> toMap({String? fcm}) => {
    "fcm_token": fcm ?? 'missing_token',
    "device_id": deviceId ?? 'missing_id',
    "app_name": "joywater",
    "instance_id": sessionId ?? 'missing_session',
    "platform": platform ?? 'missing_system',
    "os_version": osVersion ?? 'missing_build',
    "app_version": appVersion ?? 'missing_app',
    "language": language ?? 'en',
    "timezone": timezone ?? 'UTC',
    "push_enabled": pushEnabled,
  };
}

class TideCouncil {
  af.AppsFlyerOptions? options;
  af.AppsflyerSdk? sdk;

  String afUserId = "";
  String afPayload = "";

  void summon(VoidCallback onUpdate) {
    final cfg = af.AppsFlyerOptions(
      afDevKey: "qsBLmy7dAXDQhowM8V3ca4",
      appId: "6754552579",
      showDebug: true,
      timeToWaitForATTUserAuthorization: 0,
    );
    options = cfg;
    sdk = af.AppsflyerSdk(cfg);
    sdk?.initSdk(
      registerConversionDataCallback: true,
      registerOnAppOpenAttributionCallback: true,
      registerOnDeepLinkingCallback: true,
    );
    sdk?.startSDK(
      onSuccess: () {},
      onError: (int _, String __) {},
    );
    sdk?.onInstallConversionData((res) {
      afPayload = res.toString();
      onUpdate();
    });
    sdk?.getAppsFlyerUID().then((v) {
      afUserId = v.toString();
      onUpdate();
    });
  }
}

@pragma('vm:entry-point')
Future<void> fcmBackground(RemoteMessage msg) async {
  // Фоновый обработчик FCM (без логов)
}

/// Мост получения FCM-токена через нативный канал.
/// Натив должен дергать метод "setToken" на канале 'com.example.fcm/token'.
class CasinoPushBridge {
  String? _token;
  final List<void Function(String)> _awaiters = [];

  CasinoPushBridge() {
    const MethodChannel('com.example.fcm/token').setMethodCallHandler((call) async {
      if (call.method == 'setToken') {
        final String s = call.arguments as String;
        if (s.isNotEmpty) {
          _applyToken(s);
        }
      }
    });
    _restoreToken();
  }

  Future<void> _restoreToken() async {
    try {
      final sp = await SharedPreferences.getInstance();
      final cached = sp.getString(kCachedFcmKey);
      if (cached != null && cached.isNotEmpty) {
        _applyToken(cached, silent: true);
      }
    } catch (_) {}
  }

  void _applyToken(String t, {bool silent = false}) async {
    _token = t;
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(kCachedFcmKey, t);
    } catch (_) {}
    for (final fn in List.of(_awaiters)) {
      try {
        fn(t);
      } catch (_) {}
    }
    _awaiters.clear();
  }

  Future<void> ensureToken(Function(String token) onToken) async {
    try {
      await FirebaseMessaging.instance
          .requestPermission(alert: true, badge: true, sound: true);
      if (_token != null && _token!.isNotEmpty) {
        onToken(_token!);
        return;
      }
      _awaiters.add(onToken);
    } catch (_) {}
  }
}

// Волновой лоадер joywater
class WaveJoyLoader extends StatefulWidget {
  const WaveJoyLoader({Key? key}) : super(key: key);

  @override
  State<WaveJoyLoader> createState() => _WaveJoyLoaderState();
}

class _WaveJoyLoaderState extends State<WaveJoyLoader>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final baseStyle = TextStyle(
      color: Colors.lightBlueAccent.shade100,
      fontSize: 46,
      fontWeight: FontWeight.w800,
      letterSpacing: 4,
      shadows: const [
        Shadow(color: Colors.black, blurRadius: 8, offset: Offset(0, 2)),
        Shadow(color: Colors.blueAccent, blurRadius: 16, offset: Offset(0, 0)),
      ],
    );

    const text = "joywater";
    return Scaffold(
      backgroundColor: Colors.black,
      body: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          final t = _ctrl.value * 2 * 3.1415926535; // 0..2π
          final vertical = (Maths.sin(t) * 10.0);
          final scale = 1.0 + Maths.sin(t + 1.2) * 0.03;
          final tilt = Maths.sin(t + 0.8) * 0.06;

          return Container(
            alignment: Alignment.center,
            color: Colors.black,
            child: Transform.translate(
              offset: Offset(0, vertical),
              child: Transform.rotate(
                angle: tilt,
                child: Transform.scale(
                  scale: scale,
                  child: ShaderMask(
                    shaderCallback: (rect) {
                      return LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Colors.blue.shade200.withOpacity(0.9),
                          Colors.cyanAccent.withOpacity(0.9),
                          Colors.blue.shade300.withOpacity(0.9),
                        ],
                        stops: [
                          (0.2 + 0.1 * Maths.sin(t)).clamp(0.0, 1.0),
                          (0.5 + 0.1 * Maths.sin(t + 1.5)).clamp(0.0, 1.0),
                          (0.8 + 0.1 * Maths.sin(t + 3.0)).clamp(0.0, 1.0),
                        ],
                      ).createShader(rect);
                    },
                    blendMode: BlendMode.srcATop,
                    child: _WavyText(text: text, style: baseStyle, time: t),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class Maths {
  static const double pi = 3.1415926535897932;
  static double sin(double x) => _sin(x);
  static double cos(double x) => _cos(x);
}

double _sin(double x) => Math.sin(x);
double _cos(double x) => Math.cos(x);

// Текст с волной по буквам
class _WavyText extends StatelessWidget {
  final String text;
  final TextStyle style;
  final double time;

  const _WavyText({
    Key? key,
    required this.text,
    required this.style,
    required this.time,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final chars = text.split('');
    const amplitude = 10.0;
    const phaseStep = 0.6;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(chars.length, (i) {
        final phase = time + i * phaseStep;
        final dy = Maths.sin(phase) * amplitude;
        final sc = 1.0 + Maths.sin(phase + 0.9) * 0.04;
        return Transform.translate(
          offset: Offset(0, dy),
          child: Transform.scale(
            scale: sc,
            child: Text(chars[i], style: style),
          ),
        );
      }),
    );
  }
}

// Совместимость со старым именем
typedef SplashBeacon = WaveJoyLoader;

class HarborEntrance extends StatefulWidget {
  const HarborEntrance({Key? key}) : super(key: key);

  @override
  State<HarborEntrance> createState() => _HarborEntranceState();
}

class _HarborEntranceState extends State<HarborEntrance> {
  final CasinoPushBridge _bridge = CasinoPushBridge();
  bool _firedOnce = false;
  Timer? _fallback;
  bool _muteCover = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.black,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
    ));
    _bridge.ensureToken((tk) {
      _go(tk);
    });
    _fallback = Timer(const Duration(seconds: 8), () => _go(''));
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _muteCover = true);
    });
  }

  void _go(String token) {
    if (_firedOnce) return;
    _firedOnce = true;
    _fallback?.cancel();
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => HarborWeb(token: token),
      ),
    );
  }

  @override
  void dispose() {
    _fallback?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          if (!_muteCover) const SplashBeacon(),
          if (_muteCover) const Center(child: SplashBeacon()),
        ],
      ),
    );
  }
}

class ShoreModel {
  final DevicePassport passport;
  final TideCouncil council;

  ShoreModel({required this.passport, required this.council});

  Map<String, dynamic> deviceMap(String? token) => passport.toMap(fcm: token);

  Map<String, dynamic> afMap(String? token) {
    return {
      "content": {
        "af_data": council.afPayload,
        "af_id": council.afUserId,
        "fb_app_name": "joofishwater",
        "app_name": "joofishwater",
        "deep": null,
        "bundle_identifier": "com.watejoo.jowater.jowater",
        "app_version": "1.0.0",
        "apple_id": "6754552579",
        "fcm_token": token ?? "no_token",
        "device_id": passport.deviceId ?? "no_device",
        "instance_id": passport.sessionId ?? "no_instance",
        "platform": passport.platform ?? "no_type",
        "os_version": passport.osVersion ?? "no_os",
        "app_version": passport.appVersion ?? "no_app",
        "language": passport.language ?? "en",
        "timezone": passport.timezone ?? "UTC",
        "push_enabled": passport.pushEnabled,
        "useruid": council.afUserId,
      },
    };
  }
}

class WaterCourier {
  final ShoreModel model;
  final InAppWebViewController Function() web;

  WaterCourier({required this.model, required this.web});

  Future<void> pushDeviceToLocalStorage(String? token) async {
    final m = model.deviceMap(token);
    await web().evaluateJavascript(source: '''
localStorage.setItem('app_data', JSON.stringify(${jsonEncode(m)}));
''');
  }

  Future<void> pushAfSendRaw(String? token) async {
    final payload = model.afMap(token);
    final jsonString = jsonEncode(payload);
    // ignore: avoid_print
    print("loadfdar $jsonString");
    await web().evaluateJavascript(
      source: "sendRawData(${jsonEncode(jsonString)});",
    );
  }
}

Future<String> resolveFinalUrl(String startUrl, {int maxHops = 10}) async {
  final agent = HttpClient();
  try {
    var current = Uri.parse(startUrl);
    for (int i = 0; i < maxHops; i++) {
      final req = await agent.getUrl(current);
      req.followRedirects = false;
      final res = await req.close();
      if (res.isRedirect) {
        final loc = res.headers.value(HttpHeaders.locationHeader);
        if (loc == null || loc.isEmpty) break;
        final next = Uri.parse(loc);
        current = next.hasScheme ? next : current.resolveUri(next);
        continue;
      }
      return current.toString();
    }
    return current.toString();
  } catch (_) {
    return startUrl;
  } finally {
    agent.close(force: true);
  }
}

Future<void> postStatOnce({
  required String event,
  required int timeStart,
  required String url,
  required int timeFinish,
  required String appSid,
  int? firstPageLoadTs,
}) async {
  try {
    final finalUrl = await resolveFinalUrl(url);
    final payload = {
      "event": event,
      "timestart": timeStart,
      "timefinsh": timeFinish,
      "url": finalUrl,
      "appleID": "6754552579",
      "open_count": "$appSid/$timeStart",
    };
    await http.post(
      Uri.parse("$kStatBaseUrl/$appSid"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode(payload),
    );
  } catch (_) {}
}

class HarborWeb extends StatefulWidget {
  final String? token;
  const HarborWeb({super.key, required this.token});

  @override
  State<HarborWeb> createState() => _HarborWebState();
}

class _HarborWebState extends State<HarborWeb> with WidgetsBindingObserver {
  late InAppWebViewController _web;
  bool _spinner = false;
  final String _entryUrl = "https://getapp.ethinginceengly.click/";
  final DevicePassport _passport = DevicePassport();
  final TideCouncil _council = TideCouncil();
  int _revKey = 0;
  DateTime? _pausedAt;
  bool _scrim = false;
  double _warmFraction = 0.0;
  late Timer _warmTimer;
  final int _warmSeconds = 6;
  bool _cover = true;
  bool _loadedSent = false;
  int? _firstLoadTs;
  WaterCourier? _courier;
  ShoreModel? _model;
  String _currentUrl = "";
  int _startStamp = 0;

  final Set<String> _knownSchemes = {
    'tg',
    'telegram',
    'whatsapp',
    'viber',
    'skype',
    'fb-messenger',
    'sgnl',
    'tel',
    'mailto',
    'bnl',
    // Дополнительно для соцсетей (как схемы не нужны, но оставим список единообразным)
  };

  final Set<String> _knownHosts = {
    't.me',
    'telegram.me',
    'telegram.dog',
    'wa.me',
    'api.whatsapp.com',
    'chat.whatsapp.com',
    'm.me',
    'signal.me',
    'bnl.com',
    'www.bnl.com',
    // Соцсети
    'facebook.com',
    'www.facebook.com',
    'm.facebook.com',
    'l.facebook.com', // редиректы FB
    'instagram.com',
    'www.instagram.com',
    'x.com',
    'www.x.com',
    'twitter.com',
    'www.twitter.com',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _firstLoadTs = DateTime.now().millisecondsSinceEpoch;
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _cover = false);
    });
    Future.delayed(const Duration(seconds: 3), () {
      if (!mounted) return;
      setState(() {
        _scrim = true;
      });
    });
    _boot();
  }

  Future<void> _pullLoadedFlag() async {
    final sp = await SharedPreferences.getInstance();
    _loadedSent = sp.getBool(kLoadedEventLatchKey) ?? false;
  }

  Future<void> _putLoadedFlag() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setBool(kLoadedEventLatchKey, true);
    _loadedSent = true;
  }

  Future<void> sendLoadedOnce({required String url, required int timestart}) async {
    if (_loadedSent) return;
    try {
      final now = DateTime.now().millisecondsSinceEpoch;
      await postStatOnce(
        event: "Loaded",
        timeStart: timestart,
        timeFinish: now,
        url: url,
        appSid: _council.afUserId,
        firstPageLoadTs: _firstLoadTs,
      );
      await _putLoadedFlag();
    } catch (_) {}
  }

  void _boot() {
    _startWarm();
    _armFcm();
    _council.summon(() => mounted ? setState(() {}) : null);
    _bindNotificationTap();
    _preparePassport();
    Future.delayed(const Duration(seconds: 6), () async {
      await _shipPassport();
      await _shipCouncil();
    });
  }

  void _armFcm() {
    FirebaseMessaging.onMessage.listen((msg) {
      final link = msg.data['uri'];
      if (link != null) {
        _jump(link.toString());
      } else {
        _spinUp();
      }
    });
    FirebaseMessaging.onMessageOpenedApp.listen((msg) {
      final link = msg.data['uri'];
      if (link != null) {
        _jump(link.toString());
      } else {
        _spinUp();
      }
    });
  }

  void _bindNotificationTap() {
    MethodChannel('com.example.fcm/notification').setMethodCallHandler((MethodCall call) async {
      if (call.method == "onNotificationTap") {
        final Map<String, dynamic> payload = Map<String, dynamic>.from(call.arguments);
        if (payload["uri"] != null && !payload["uri"].toString().contains("Нет URI")) {
          if (!mounted) return;
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (context) => AquaDeck(payload["uri"])),
                (route) => false,
          );
        }
      }
    });
  }

  Future<void> _preparePassport() async {
    try {
      await _passport.assemble();
      await _requestPushPermission();
      _model = ShoreModel(passport: _passport, council: _council);
      await _pullLoadedFlag();
    } catch (_) {}
  }

  Future<void> _requestPushPermission() async {
    FirebaseMessaging fm = FirebaseMessaging.instance;
    await fm.requestPermission(alert: true, badge: true, sound: true);
  }

  void _jump(String link) async {
    if (!mounted) return;
    await _web.loadUrl(urlRequest: URLRequest(url: WebUri(link)));
  }

  void _spinUp() async {
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) {
        _web.loadUrl(urlRequest: URLRequest(url: WebUri(_entryUrl)));
      }
    });
  }

  Future<void> _shipPassport() async {
    if (!mounted) return;
    setState(() => _spinner = true);
    try {
      await _courier?.pushDeviceToLocalStorage(widget.token);
    } finally {
      if (mounted) setState(() => _spinner = false);
    }
  }

  Future<void> _shipCouncil() async {
    await _courier?.pushAfSendRaw(widget.token);
  }

  void _startWarm() {
    int ticks = 0;
    _warmFraction = 0.0;
    _warmTimer = Timer.periodic(const Duration(milliseconds: 100), (t) {
      if (!mounted) return;
      setState(() {
        ticks++;
        _warmFraction = ticks / (_warmSeconds * 10);
        if (_warmFraction >= 1.0) {
          _warmFraction = 1.0;
          _warmTimer.cancel();
        }
      });
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused) {
      _pausedAt = DateTime.now();
    }
    if (s == AppLifecycleState.resumed) {
      if (Platform.isIOS && _pausedAt != null) {
        final now = DateTime.now();
        final dur = now.difference(_pausedAt!);
        if (dur > const Duration(minutes: 25)) {
          _reopen();
        }
      }
      _pausedAt = null;
    }
  }

  void _reopen() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (context) => HarborWeb(token: widget.token),
        ),
            (route) => false,
      );
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _warmTimer.cancel();
    super.dispose();
  }

  bool _isBareEmail(Uri u) {
    final s = u.scheme;
    if (s.isNotEmpty) return false;
    final raw = u.toString();
    return raw.contains('@') && !raw.contains(' ');
  }

  Uri _emailize(Uri u) {
    final full = u.toString();
    final parts = full.split('?');
    final email = parts.first;
    final qp =
    parts.length > 1 ? Uri.splitQueryString(parts[1]) : <String, String>{};
    return Uri(
      scheme: 'mailto',
      path: email,
      queryParameters: qp.isEmpty ? null : qp,
    );
  }

  // Расширили определение "платформенных" ссылок, включая соцсети
  bool _isPlatformish(Uri u) {
    final s = u.scheme.toLowerCase();
    if (_knownSchemes.contains(s)) return true;
    if (s == 'http' || s == 'https') {
      final h = u.host.toLowerCase();
      if (_knownHosts.contains(h)) return true;
      if (h.endsWith('t.me')) return true;
      if (h.endsWith('wa.me')) return true;
      if (h.endsWith('m.me')) return true;
      if (h.endsWith('signal.me')) return true;
      // Соцсети домены уже в _knownHosts
    }
    return false;
  }

  // Переводим специфические схемы и маски в пригодные http(s)-ссылки. Добавлены соцсети.
  Uri _httpize(Uri u) {
    final s = u.scheme.toLowerCase();

    // Telegram
    if (s == 'tg' || s == 'telegram') {
      final qp = u.queryParameters;
      final domain = qp['domain'];
      if (domain != null && domain.isNotEmpty) {
        return Uri.https('t.me', '/$domain', {
          if (qp['start'] != null) 'start': qp['start']!,
        });
      }
      final path = u.path.isNotEmpty ? u.path : '';
      return Uri.https(
        't.me',
        '/$path',
        u.queryParameters.isEmpty ? null : u.queryParameters,
      );
    }
    if ((s == 'http' || s == 'https') && u.host.toLowerCase().endsWith('t.me')) {
      return u;
    }

    // Viber/Skype — как есть
    if (s == 'viber' || s == 'skype') {
      return u;
    }

    // WhatsApp
    if (s == 'whatsapp') {
      final qp = u.queryParameters;
      final phone = qp['phone'];
      final text = qp['text'];
      if (phone != null && phone.isNotEmpty) {
        return Uri.https('wa.me', '/${_digits(phone)}', {
          if (text != null && text.isNotEmpty) 'text': text
        });
      }
      return Uri.https('wa.me', '/', {
        if (text != null && text.isNotEmpty) 'text': text
      });
    }
    if ((s == 'http' || s == 'https') &&
        (u.host.toLowerCase().endsWith('wa.me') ||
            u.host.toLowerCase().endsWith('whatsapp.com'))) {
      return u;
    }

    // FB Messenger
    if (s == 'fb-messenger') {
      final path = u.pathSegments.isNotEmpty ? u.pathSegments.join('/') : '';
      final id = u.queryParameters['id'] ?? u.queryParameters['user'] ?? path;
      if (id.isNotEmpty) {
        return Uri.https(
          'm.me',
          '/$id',
          u.queryParameters.isEmpty ? null : u.queryParameters,
        );
      }
      return Uri.https(
        'm.me',
        '/',
        u.queryParameters.isEmpty ? null : u.queryParameters,
      );
    }

    // Signal
    if (s == 'sgnl') {
      final ph = u.queryParameters['phone'];
      final un = u.queryParameters['username'];
      if (ph != null && ph.isNotEmpty) {
        return Uri.https('signal.me', '/#p/${_digits(ph)}');
      }
      if (un != null && un.isNotEmpty) {
        return Uri.https('signal.me', '/#u/$un');
      }
      final path = u.pathSegments.join('/');
      if (path.isNotEmpty) {
        return Uri.https(
          'signal.me',
          '/$path',
          u.queryParameters.isEmpty ? null : u.queryParameters,
        );
      }
      return u;
    }

    // Телефон/почта/BNL
    if (s == 'tel') {
      return Uri.parse('tel:${_digits(u.path)}');
    }
    if (s == 'mailto') {
      return u;
    }
    if (s == 'bnl') {
      final newPath = u.path.isNotEmpty ? u.path : '';
      return Uri.https(
        'bnl.com',
        '/$newPath',
        u.queryParameters.isEmpty ? null : u.queryParameters,
      );
    }

    // Соцсети — нормализуем
    if (s == 'http' || s == 'https') {
      final host = u.host.toLowerCase();

      // l.facebook.com — внешний редирект, тащим истинную ссылку из ?u=
      if (host == 'l.facebook.com') {
        final qp = u.queryParameters;
        final raw = qp['u'];
        if (raw != null && raw.isNotEmpty) {
          // Попытаемся распарсить u
          try {
            final inner = Uri.parse(raw);
            if (inner.hasScheme) return inner;
          } catch (_) {}
          // fallback — вернём как есть исходную
        }
        return u;
      }

      // Facebook основные домены
      if (host == 'facebook.com' ||
          host == 'www.facebook.com' ||
          host == 'm.facebook.com') {
        // Оставляем как есть, откроем во внешнем браузере
        return u;
      }

      // Instagram
      if (host == 'instagram.com' || host == 'www.instagram.com') {
        return u;
      }

      // X / Twitter
      if (host == 'x.com' ||
          host == 'www.x.com' ||
          host == 'twitter.com' ||
          host == 'www.twitter.com') {
        return u;
      }
    }

    return u;
  }

  Future<bool> _openEmailViaWeb(Uri mailto) async {
    final u = _gmailize(mailto);
    return await _openWeb(u);
  }

  Uri _gmailize(Uri m) {
    final qp = m.queryParameters;
    final params = <String, String>{
      'view': 'cm',
      'fs': '1',
      if (m.path.isNotEmpty) 'to': m.path,
      if ((qp['subject'] ?? '').isNotEmpty) 'su': qp['subject']!,
      if ((qp['body'] ?? '').isNotEmpty) 'body': qp['body']!,
      if ((qp['cc'] ?? '').isNotEmpty) 'cc': qp['cc']!,
      if ((qp['bcc'] ?? '').isNotEmpty) 'bcc': qp['bcc']!,
    };
    return Uri.https('mail.google.com', '/mail/', params);
  }

  Future<bool> _openWeb(Uri u) async {
    try {
      if (await launchUrl(u, mode: LaunchMode.inAppBrowserView)) return true;
      return await launchUrl(u, mode: LaunchMode.externalApplication);
    } catch (_) {
      try {
        return await launchUrl(u, mode: LaunchMode.externalApplication);
      } catch (_) {
        return false;
      }
    }
  }

  String _digits(String s) => s.replaceAll(RegExp(r'[^0-9+]'), '');

  // Унифицированный обработчик соцсетей/мессенджеров/почты/телефонных ссылок
  Future<bool> _handleSpecialUrl(Uri uri) async {
    if (_isBareEmail(uri)) {
      final mailto = _emailize(uri);
      await _openEmailViaWeb(mailto);
      return true;
    }

    final sch = uri.scheme.toLowerCase();
    if (sch == 'mailto') {
      await _openEmailViaWeb(uri);
      return true;
    }
    if (sch == 'tel') {
      try {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {}
      return true;
    }

    if (_isPlatformish(uri)) {
      final web = _httpize(uri);

      // Если это соцсети — открываем браузер/соотв. приложение
      final host = web.host.toLowerCase();
      final isFacebook = host == 'facebook.com' || host == 'www.facebook.com' || host == 'm.facebook.com' || host == 'l.facebook.com';
      final isInstagram = host == 'instagram.com' || host == 'www.instagram.com';
      final isX = host == 'x.com' || host == 'www.x.com' || host == 'twitter.com' || host == 'www.twitter.com';

      if (isFacebook || isInstagram || isX) {
        await _openWeb(web);
        return true;
      }

      if (web.scheme == 'http' || web.scheme == 'https') {
        await _openWeb(web);
      } else {
        try {
          if (await canLaunchUrl(uri)) {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          } else if (web != uri && (web.scheme == 'http' || web.scheme == 'https')) {
            await _openWeb(web);
          }
        } catch (_) {}
      }
      return true;
    }

    if (sch != 'http' && sch != 'https') {
      return true; // блокируем в WebView
    }

    return false; // пусть WebView грузит обычные http/https
  }

  @override
  Widget build(BuildContext context) {
    _bindNotificationTap();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            if (_cover)
              const SplashBeacon()
            else
              Container(
                color: Colors.black,
                child: Stack(
                  children: [
                    InAppWebView(
                      key: ValueKey(_revKey),
                      initialSettings: InAppWebViewSettings(
                        javaScriptEnabled: true,
                        disableDefaultErrorPage: true,
                        mediaPlaybackRequiresUserGesture: false,
                        allowsInlineMediaPlayback: true,
                        allowsPictureInPictureMediaPlayback: true,
                        useOnDownloadStart: true,
                        javaScriptCanOpenWindowsAutomatically: true,
                        useShouldOverrideUrlLoading: true,
                        supportMultipleWindows: true,
                        transparentBackground: true,
                      ),
                      initialUrlRequest: URLRequest(url: WebUri(_entryUrl)),
                      onWebViewCreated: (c) {
                        _web = c;
                        _model ??= ShoreModel(passport: _passport, council: _council);
                        _courier ??= WaterCourier(model: _model!, web: () => _web);
                        _web.addJavaScriptHandler(
                          handlerName: 'onServerResponse',
                          callback: (args) async {
                            try {
                              if (args.isNotEmpty && args[0] is Map) {
                                final saved = (args[0]['savedata']?.toString() ?? '');
                                // ignore: avoid_print
                                print("savedataload ${args[0]['savedata']}");
                                if (saved =="false") {
                                  Navigator.pushAndRemoveUntil(
                                    context,
                                    MaterialPageRoute(builder: (context) => const WaterFlow()),
                                        (route) => false,
                                  );
                                } else {
                                  // остаёмся на текущем экране
                                }
                              }
                            } catch (_) {}
                            if (args.isEmpty) return null;
                            try {
                              return args.reduce((curr, next) => curr + next);
                            } catch (_) {
                              return args.first;
                            }
                          },
                        );
                      },
                      onLoadStart: (c, u) async {
                        setState(() {
                          _startStamp = DateTime.now().millisecondsSinceEpoch;
                        });
                        setState(() => _spinner = true);
                        final v = u;
                        if (v != null) {
                          if (await _handleSpecialUrl(v)) {
                            try {
                              await c.stopLoading();
                            } catch (_) {}
                            return;
                          }
                        }
                      },
                      onLoadError: (controller, url, code, message) async {
                        final now = DateTime.now().millisecondsSinceEpoch;
                        final ev = "InAppWebViewError(code=$code, message=$message)";
                        await postStatOnce(
                          event: ev,
                          timeStart: now,
                          timeFinish: now,
                          url: url?.toString() ?? '',
                          appSid: _council.afUserId,
                          firstPageLoadTs: _firstLoadTs,
                        );
                        if (mounted) setState(() => _spinner = false);
                      },
                      onReceivedHttpError: (controller, request, errorResponse) async {
                        final now = DateTime.now().millisecondsSinceEpoch;
                        final ev = "HTTPError(status=${errorResponse.statusCode}, reason=${errorResponse.reasonPhrase})";
                        await postStatOnce(
                          event: ev,
                          timeStart: now,
                          timeFinish: now,
                          url: request.url?.toString() ?? '',
                          appSid: _council.afUserId,
                          firstPageLoadTs: _firstLoadTs,
                        );
                      },
                      onReceivedError: (controller, request, error) async {
                        final now = DateTime.now().millisecondsSinceEpoch;
                        final desc = (error.description ?? '').toString();
                        final ev = "WebResourceError(code=$error, message=$desc)";
                        await postStatOnce(
                          event: ev,
                          timeStart: now,
                          timeFinish: now,
                          url: request.url?.toString() ?? '',
                          appSid: _council.afUserId,
                          firstPageLoadTs: _firstLoadTs,
                        );
                      },
                      onLoadStop: (c, u) async {
                        await c.evaluateJavascript(source: "console.log('Harbor up!');");
                        await _shipPassport();
                        await _shipCouncil();
                        setState(() {
                          _currentUrl = u.toString();
                        });
                        Future.delayed(const Duration(seconds: 20), () {
                          sendLoadedOnce(
                            url: _currentUrl.toString(),
                            timestart: _startStamp,
                          );
                        });
                        if (mounted) setState(() => _spinner = false);
                      },
                      shouldOverrideUrlLoading: (c, action) async {
                        final uri = action.request.url;
                        if (uri == null) {
                          return NavigationActionPolicy.ALLOW;
                        }
                        final handled = await _handleSpecialUrl(uri);
                        if (handled) {
                          return NavigationActionPolicy.CANCEL;
                        }
                        return NavigationActionPolicy.ALLOW;
                      },
                      onCreateWindow: (c, req) async {
                        final uri = req.request.url;
                        if (uri == null) return false;
                        final handled = await _handleSpecialUrl(uri);
                        if (handled) return false;
                        if (uri.scheme == 'http' || uri.scheme == 'https') {
                          c.loadUrl(urlRequest: URLRequest(url: uri));
                        }
                        return false;
                      },
                      onDownloadStartRequest: (c, req) async {
                        // На всякий случай тоже обрабатываем соцсети/редиректы
                        final handled = await _handleSpecialUrl(req.url);
                        if (!handled) {
                          await _openWeb(req.url);
                        }
                      },
                    ),
                    Visibility(
                      visible: !_scrim,
                      child: const SplashBeacon(),
                    ),
                    if (_spinner)
                      const IgnorePointer(
                        ignoring: true,
                        child: Center(
                          child: CircularProgressIndicator(color: Colors.white),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  FirebaseMessaging.onBackgroundMessage(fcmBackground);

  if (Platform.isAndroid) {
    await InAppWebViewController.setWebContentsDebuggingEnabled(true);
  }
  await SystemChrome.setPreferredOrientations(
    [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown],
  );
  tz_data.initializeTimeZones();

  runApp(
    const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: HarborEntrance(),
    ),
  );
}