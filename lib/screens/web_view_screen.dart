import 'dart:io';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../pipeline/beacon.dart';
import '../theme/app_theme.dart';

class WebViewScreen extends StatefulWidget {
  const WebViewScreen({super.key, required this.title, required this.url});

  final String title;
  final String url;

  @override
  State<WebViewScreen> createState() => _WebViewScreenState();
}

class _WebViewScreenState extends State<WebViewScreen> {
  late final WebViewController _controller;
  bool _loading = true;
  bool _error = false;
  int _progress = 0;

  @override
  void initState() {
    super.initState();
    Beacon.screen('menu_web');
    Beacon.tag('menu_web_title', widget.title);
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (int progress) {
            if (!mounted) return;
            setState(() => _progress = progress);
          },
          onPageStarted: (_) {
            if (!mounted) return;
            setState(() {
              _loading = true;
              _error = false;
            });
          },
          onPageFinished: (_) {
            if (!mounted) return;
            setState(() => _loading = false);
          },
          onWebResourceError: (WebResourceError err) {
            if (!mounted) return;
            if (err.isForMainFrame ?? true) {
              setState(() {
                _error = true;
                _loading = false;
              });
            }
          },
        ),
      );
    _load();
  }

  void _load() {
    setState(() {
      _error = false;
      _loading = true;
    });
    try {
      _controller.loadRequest(Uri.parse(widget.url));
    } catch (e) {
      setState(() {
        _error = true;
        _loading = false;
      });
    }
  }

  Future<bool> _handleBack() async {
    if (await _controller.canGoBack()) {
      await _controller.goBack();
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) async {
        if (didPop) return;
        final NavigatorState navigator = Navigator.of(context);
        final bool shouldPop = await _handleBack();
        if (shouldPop && mounted) {
          navigator.pop();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          title: Text(widget.title),
          backgroundColor: AppTheme.background,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        body: SafeArea(
          child: Stack(
            children: <Widget>[
              if (!_error)
                WebViewWidget(controller: _controller)
              else
                _ErrorView(onRetry: _load),
              if (_loading && !_error)
                LinearProgressIndicator(
                  value: _progress > 0 ? _progress / 100 : null,
                  backgroundColor: Colors.black.withValues(alpha: 0.05),
                  valueColor:
                      const AlwaysStoppedAnimation<Color>(AppTheme.accent),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(
            Icons.wifi_off_rounded,
            size: 56,
            color: Color(0xFF445070),
          ),
          const SizedBox(height: 14),
          const Text(
            'Unable to load page',
            style: TextStyle(
              color: Color(0xFF23283A),
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            Platform.isAndroid
                ? 'Please check your internet connection and try again.'
                : 'Please check your connection and try again.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF6B7391),
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.accent,
              foregroundColor: Colors.black,
            ),
          ),
        ],
      ),
    );
  }
}
