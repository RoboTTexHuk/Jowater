import 'dart:convert';
import 'dart:io';

import 'package:appsflyer_sdk/appsflyer_sdk.dart' show AppsFlyerOptions, AppsflyerSdk;
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show MethodCall, MethodChannel, SystemUiOverlayStyle;
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:timezone/data/latest.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'main.dart' show MainHandler, WebPage, PortalView, ScreenPortal, GateVortex, ZxHubView, hvViewModel, crHarbor;

// FCM Background Handler (водный стиль)
@pragma('vm:entry-point')
Future<void> tideBgCurrent(RemoteMessage wave) async {
  print("Wave ID: ${wave.messageId}");
  print("Wave Data: ${wave.data}");
}

// Главный водный экран с WebView и всей логикой
class AquaDeck extends StatefulWidget with WidgetsBindingObserver {
  String sourceStream;
  AquaDeck(this.sourceStream, {super.key});
  @override
  State<AquaDeck> createState() => _AquaDeckState(sourceStream);
}

class _AquaDeckState extends State<AquaDeck> with WidgetsBindingObserver {
  _AquaDeckState(this._currentSource);

  late InAppWebViewController _surfCtrl;
  String? _fcWaveToken;
  String? _reefId;
  String? _installTag;
  String? _platformTide;
  String? _osRipple;
  String? _appCreek;
  bool _pushEnabled = true;
  bool _isLoading = false;
  var _gateOpen = true;
  String _currentSource;
  DateTime? _sleepAt;

  // AppBar back arrow availability
  bool _canSurfBack = false;

  // внешний мир (tg/wa/bnl)
  final Set<String> _outerHosts = {
    't.me', 'telegram.me', 'telegram.dog',
    'wa.me', 'api.whatsapp.com', 'chat.whatsapp.com',
    'bnl.com', 'www.bnl.com',
  };
  final Set<String> _outerSchemes = {'tg', 'telegram', 'whatsapp', 'bnl'};

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState sea) {
    if (sea == AppLifecycleState.paused) {
      _sleepAt = DateTime.now();
    }
    if (sea == AppLifecycleState.resumed) {
      if (Platform.isIOS && _sleepAt != null) {
        final now = DateTime.now();
        final span = now.difference(_sleepAt!);
        if (span > const Duration(minutes: 25)) {
          _hardReentry();
        }
      }
      _sleepAt = null;
    }
  }

  void _hardReentry() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (context) =>AquaDeck( ""),
        ),
            (route) => false,
      );
    });
  }

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    FirebaseMessaging.onBackgroundMessage(tideBgCurrent);
    _igniteAppsFlyer();
    _moorFCM();
    _scanBuoy();
    _bindFCMForeground();
    _hookBellChannel();

    Future.delayed(const Duration(seconds: 2), () {
      // зарезервировано для поздней инициализации
    });
    Future.delayed(const Duration(seconds: 6), () {
      // резерв
    });
  }

  void _bindFCMForeground() {
    FirebaseMessaging.onMessage.listen((RemoteMessage swell) {
      if (swell.data['uri'] != null) {
        _sailTo(swell.data['uri'].toString());
      } else {
        _returnToHarbor();
      }
    });

    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage swell) {
      if (swell.data['uri'] != null) {
        _sailTo(swell.data['uri'].toString());
      } else {
        _returnToHarbor();
      }
    });
  }

  void _sailTo(String inlet) async {
    if (_surfCtrl != null) {
      await _surfCtrl.loadUrl(
        urlRequest: URLRequest(url: WebUri(inlet)),
      );
      await _updateBackTide();
    }
  }

  void _returnToHarbor() async {
    Future.delayed(const Duration(seconds: 3), () {
      if (_surfCtrl != null) {
        _surfCtrl.loadUrl(
          urlRequest: URLRequest(url: WebUri(_currentSource)),
        );
        _updateBackTide();
      }
    });
  }

  Future<void> _moorFCM() async {
    FirebaseMessaging buoy = FirebaseMessaging.instance;
    NotificationSettings foam = await buoy.requestPermission(alert: true, badge: true, sound: true);
    _fcWaveToken = await buoy.getToken();
  }

  AppsflyerSdk? _appsTide;
  String _afCurrents = "";
  String _afUID = "";

  void _igniteAppsFlyer() {
    final AppsFlyerOptions tideOpts = AppsFlyerOptions(
      afDevKey: "qsBLmy7dAXDQhowM8V3ca4",
      appId: "6745261464",
      showDebug: true,
    );
    _appsTide = AppsflyerSdk(tideOpts);
    _appsTide?.initSdk(
      registerConversionDataCallback: true,
      registerOnAppOpenAttributionCallback: true,
      registerOnDeepLinkingCallback: true,
    );
    _appsTide?.startSDK(
      onSuccess: () => print("AppsFlyer OK"),
      onError: (int c, String m) => print("AppsFlyer Error: $c $m"),
    );
    _appsTide?.onInstallConversionData((delta) {
      setState(() {
        _afCurrents = delta.toString();
        _afUID = delta['payload']['af_status'].toString();
      });
    });
    _appsTide?.getAppsFlyerUID().then((v) {
      setState(() {
        _afUID = v.toString();
      });
    });
  }

  Future<void> _scanBuoy() async {
    try {
      final sonar = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final a = await sonar.androidInfo;
        _reefId = a.id;
        _platformTide = "android";
        _installTag = a.version.release;
      } else if (Platform.isIOS) {
        final i = await sonar.iosInfo;
        _reefId = i.identifierForVendor;
        _platformTide = "ios";
        _installTag = i.systemVersion;
      }
      final pkg = await PackageInfo.fromPlatform();
      _osRipple = Platform.localeName.split('_')[0];
      _appCreek = timezone.local.name;
    } catch (e) {
      debugPrint("Device Info Error: $e");
    }
  }

  void _hookBellChannel() {
    MethodChannel('com.example.fcm/notification').setMethodCallHandler((call) async {
      if (call.method == "onNotificationTap") {
        final Map<String, dynamic> surge = Map<String, dynamic>.from(
          call.arguments,
        );
        print("URI data ${surge['uri']}");
        if (surge["uri"] != null && !surge["uri"].contains("Нет URI")) {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (context) => AquaDeck(surge["uri"])),
                (route) => false,
          );
        }
      }
    });
  }

  Future<void> _updateBackTide() async {
    try {
      if (_surfCtrl == null) return;
      final canBack = await _surfCtrl.canGoBack();
      if (mounted) {
        setState(() {
          _canSurfBack = canBack;
        });
      }
    } catch (_) {}
  }

  Future<void> _splashBackIfAny() async {
    try {
      if (_surfCtrl == null) return;
      if (await _surfCtrl.canGoBack()) {
        await _surfCtrl.goBack();
        await _updateBackTide();
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    _hookBellChannel();

    final night = MediaQuery.of(context).platformBrightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: night ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
      child: Scaffold(

        body: Stack(
          children: [
            InAppWebView(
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
              ),
              initialUrlRequest: URLRequest(url: WebUri(_currentSource)),
              onWebViewCreated: (current) {
                _surfCtrl = current;
                _surfCtrl.addJavaScriptHandler(
                  handlerName: 'onServerResponse',
                  callback: (args) {
                    print("JS Args: $args");
                    return args.reduce((v, e) => v + e);
                  },
                );
                _updateBackTide();
              },
              onLoadStart: (current, uri) async {
                if (uri != null) {
                  if (_looksLikeMessageBottle(uri)) {
                    try {
                      await current.stopLoading();
                    } catch (_) {}
                    final mail = _castToMailto(uri);
                    await _openMailInSurf(mail);
                    return;
                  }
                  final scheme = uri.scheme.toLowerCase();
                  if (scheme != 'http' && scheme != 'https') {
                    try {
                      await current.stopLoading();
                    } catch (_) {}
                  }
                }
                await _updateBackTide();
              },
              onLoadStop: (current, uri) async {
                await current.evaluateJavascript(
                  source: "console.log('Hello from JS!');",
                );
                await _updateBackTide();
              },
              onLoadError: (current, uri, code, msg) async {
                await _updateBackTide();
              },
              onUpdateVisitedHistory: (controller, url, isReload) async {
                await _updateBackTide();
              },
              shouldOverrideUrlLoading: (current, nav) async {
                final uri = nav.request.url;
                if (uri == null) return NavigationActionPolicy.ALLOW;

                if (_looksLikeMessageBottle(uri)) {
                  final mail = _castToMailto(uri);
                  await _openMailInSurf(mail);
                  return NavigationActionPolicy.CANCEL;
                }

                final scheme = uri.scheme.toLowerCase();

                if (scheme == 'mailto') {
                  await _openMailInSurf(uri);
                  return NavigationActionPolicy.CANCEL;
                }

                if (_isOpenSea(uri)) {
                  await _openInOuterSurf(_toOpenSeaHttp(uri));
                  return NavigationActionPolicy.CANCEL;
                }

                if (scheme != 'http' && scheme != 'https') {
                  return NavigationActionPolicy.CANCEL;
                }

                return NavigationActionPolicy.ALLOW;
              },
              onCreateWindow: (current, req) async {
                final uri = req.request.url;
                if (uri == null) return false;

                if (_looksLikeMessageBottle(uri)) {
                  final mail = _castToMailto(uri);
                  await _openMailInSurf(mail);
                  return false;
                }

                final scheme = uri.scheme.toLowerCase();

                if (scheme == 'mailto') {
                  await _openMailInSurf(uri);
                  return false;
                }

                if (_isOpenSea(uri)) {
                  await _openInOuterSurf(_toOpenSeaHttp(uri));
                  return false;
                }

                if (scheme == 'http' || scheme == 'https') {
                  current.loadUrl(urlRequest: URLRequest(url: uri));
                }
                return false;
              },
            ),
            if (_isLoading)
              Visibility(
                visible: !_isLoading,
                child: SizedBox.expand(
                  child: Container(
                    color: Colors.black,
                    child: Center(
                      child: CircularProgressIndicator(
                        backgroundColor: Colors.grey.shade800,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.yellow),
                        strokeWidth: 8,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // Похоже на e-mail без схемы (сообщение в бутылке)
  bool _looksLikeMessageBottle(Uri uri) {
    final s = uri.scheme;
    if (s.isNotEmpty) return false;
    final raw = uri.toString();
    return raw.contains('@') && !raw.contains(' ');
  }

  // Преобразуем к mailto
  Uri _castToMailto(Uri uri) {
    final full = uri.toString();
    final bits = full.split('?');
    final who = bits.first;
    final qp = bits.length > 1 ? Uri.splitQueryString(bits[1]) : <String, String>{};
    return Uri(
      scheme: 'mailto',
      path: who,
      queryParameters: qp.isEmpty ? null : qp,
    );
  }

  // Открытие “внешнего моря” (tg/wa/bnl)
  bool _isOpenSea(Uri uri) {
    final scheme = uri.scheme.toLowerCase();
    if (_outerSchemes.contains(scheme)) return true;

    if (scheme == 'http' || scheme == 'https') {
      final h = uri.host.toLowerCase();
      if (_outerHosts.contains(h)) return true;
    }
    return false;
  }

  Uri _toOpenSeaHttp(Uri uri) {
    final scheme = uri.scheme.toLowerCase();

    if (scheme == 'tg' || scheme == 'telegram') {
      final qp = uri.queryParameters;
      final domain = qp['domain'];
      if (domain != null && domain.isNotEmpty) {
        return Uri.https('t.me', '/$domain', {
          if (qp['start'] != null) 'start': qp['start']!,
        });
      }
      final path = uri.path.isNotEmpty ? uri.path : '';
      return Uri.https('t.me', '/$path', uri.queryParameters.isEmpty ? null : uri.queryParameters);
    }

    if (scheme == 'whatsapp') {
      final qp = uri.queryParameters;
      final phone = qp['phone'];
      final text = qp['text'];
      if (phone != null && phone.isNotEmpty) {
        return Uri.https('wa.me', '/${_onlyDigits(phone)}', {
          if (text != null && text.isNotEmpty) 'text': text,
        });
      }
      return Uri.https('wa.me', '/', {if (text != null && text.isNotEmpty) 'text': text});
    }

    if (scheme == 'bnl') {
      final newPath = uri.path.isNotEmpty ? uri.path : '';
      return Uri.https('bnl.com', '/$newPath', uri.queryParameters.isEmpty ? null : uri.queryParameters);
    }

    return uri;
  }

  // Открыть писмо через Gmail Web
  Future<bool> _openMailInSurf(Uri mail) async {
    final g = _toGmail(mail);
    return await _openInOuterSurf(g);
  }

  Uri _toGmail(Uri mail) {
    final qp = mail.queryParameters;
    final params = <String, String>{
      'view': 'cm',
      'fs': '1',
      if (mail.path.isNotEmpty) 'to': mail.path,
      if ((qp['subject'] ?? '').isNotEmpty) 'su': qp['subject']!,
      if ((qp['body'] ?? '').isNotEmpty) 'body': qp['body']!,
      if ((qp['cc'] ?? '').isNotEmpty) 'cc': qp['cc']!,
      if ((qp['bcc'] ?? '').isNotEmpty) 'bcc': qp['bcc']!,
    };
    return Uri.https('mail.google.com', '/mail/', params);
  }

  Future<bool> _openInOuterSurf(Uri uri) async {
    try {
      if (await launchUrl(uri, mode: LaunchMode.inAppBrowserView)) return true;
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('openInAppBrowser error: $e; url=$uri');
      try {
        return await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {
        return false;
      }
    }
  }

  String _onlyDigits(String s) => s.replaceAll(RegExp(r'[^0-9+]'), '');
}