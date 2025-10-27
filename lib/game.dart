// Экран WaterFlow (из предыдущей части диалога) — чтобы навигация не ломалась
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'main.dart';

class WaterFlow extends StatefulWidget {
  const WaterFlow({super.key});
  @override
  State<WaterFlow> createState() => _WaterFlowCurrent();
}

class _WaterFlowCurrent extends State<WaterFlow> with WidgetsBindingObserver {
  InAppWebViewController? _current;
  bool _ripple = true;
  bool _canGoBack = false;

  Future<void> _updateCanGoBack() async {
    if (_current == null) return;
    try {
      final v = await _current!.canGoBack();
      if (mounted) setState(() => _canGoBack = v);
    } catch (_) {}
  }

  Future<void> _goBackIfPossible() async {
    if (_current == null) return;
    try {
      if (await _current!.canGoBack()) {
        await _current!.goBack();
        await _updateCanGoBack();
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        // Верхняя чёрная панель с белой стрелкой, если есть история назад
        appBar: AppBar(
          backgroundColor: Colors.black,
          elevation: 0,
          automaticallyImplyLeading: false,
          titleSpacing: 0,
          title: Row(
            children: [
              if (_canGoBack)
                IconButton(
                  tooltip: 'Back',
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                  onPressed: _goBackIfPossible,
                ),
            ],
          ),
        ),
        backgroundColor: Colors.white,
        body: Stack(
          children: [
            InAppWebView(
              initialFile: 'assets/water.html',
              initialSettings:  InAppWebViewSettings(
                javaScriptEnabled: true,
                supportZoom: false,
                disableHorizontalScroll: false,
                disableVerticalScroll: false,
              ),
              onWebViewCreated: (current) async {
                _current = current;
                await _updateCanGoBack();
              },
              onLoadStart: (current, wave) async {
                setState(() => _ripple = true);
                await _updateCanGoBack();
              },
              onLoadStop: (current, wave) async {
                setState(() => _ripple = false);
                await _updateCanGoBack();
              },
              onLoadError: (current, wave, code, msg) async {
                setState(() => _ripple = false);
                await _updateCanGoBack();
              },
              // На всякий случай обновляем доступность назад и при изменении истории
              onUpdateVisitedHistory: (controller, url, isReload) async {
                await _updateCanGoBack();
              },
            ),
            if (_ripple) const WaveJoyLoader(),
          ],
        ),
      ),
    );
  }
}