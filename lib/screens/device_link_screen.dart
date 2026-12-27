import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DeviceLinkScreen extends StatefulWidget {
  const DeviceLinkScreen({super.key});

  @override
  State<DeviceLinkScreen> createState() => _DeviceLinkScreenState();
}

class _DeviceLinkScreenState extends State<DeviceLinkScreen> {
  static const _storageKey = 'device_link_mock_v1';
  final _random = Random();
  _MockLink? _link;
  bool _busy = true;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _newCode([String? previous]) {
    String code;
    do {
      code = _random.nextInt(1000000).toString().padLeft(6, '0');
    } while (code == previous);
    return code;
  }

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _loadFailed = false;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = _MockLink.decode(prefs.getString(_storageKey));
      final link = stored ?? _MockLink(code: _newCode());
      if (stored == null && !await prefs.setString(_storageKey, link.encode())) {
        throw StateError('Could not save mock link');
      }
      if (!mounted) return;
      setState(() {
        _link = link;
        _busy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadFailed = true;
        _busy = false;
      });
    }
  }

  Future<void> _save(_MockLink link) async {
    setState(() => _busy = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setString(_storageKey, link.encode())) {
        throw StateError('Could not save mock link');
      }
      if (!mounted) return;
      setState(() => _link = link);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Yerel durum kaydedilemedi. Tekrar deneyin.')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final link = _link;
    return Scaffold(
      appBar: AppBar(title: const Text('TV / Masaüstü eşleştirme')),
      body: _loadFailed
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Yerel durum yüklenemedi.'),
                  TextButton(onPressed: _load, child: const Text('Tekrar dene')),
                ],
              ),
            )
          : link == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    Text(
                      'Yalnızca yerel eşleştirme demosu',
                      style: Theme.of(context).textTheme.titleLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Bu ekran gerçek bir cihaza bağlanmaz veya veri senkronize etmez. '
                      'Durum yalnızca bu cihazda saklanır.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    Center(
                      child: QrImageView(
                        key: ValueKey(link.code),
                        data: link.code,
                        size: 200,
                        backgroundColor: Colors.white,
                        semanticsLabel: 'Demo kodu: ${link.code}',
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'QR yalnızca aşağıdaki demo kodunu içerir; taramak bağlantı kurmaz.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    SelectableText(
                      link.code,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 24),
                    Center(
                      child: Wrap(
                        spacing: 8,
                        children: [
                          for (final target in _MockTarget.values)
                            ChoiceChip(
                              label: Text(target.label),
                              selected: link.target == target,
                              onSelected: _busy || link.target == target
                                  ? null
                                  : (_) => _save(_MockLink(
                                        code: link.code,
                                        target: target,
                                      )),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      link.simulated
                          ? 'Yerel demo durumu: ${link.target.label} seçildi (gerçek bağlantı yok).'
                          : 'Yerel demo durumu: henüz simüle edilmedi.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _busy || link.simulated
                          ? null
                          : () => _save(_MockLink(
                                code: link.code,
                                target: link.target,
                                simulated: true,
                              )),
                      child: const Text('Yerel eşleştirmeyi simüle et'),
                    ),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => _save(_MockLink(
                                code: _newCode(link.code),
                                target: link.target,
                              )),
                      child: const Text('Demoyu sıfırla ve yeni kod oluştur'),
                    ),
                  ],
                ),
    );
  }
}

enum _MockTarget {
  tv('TV'),
  desktop('Masaüstü');

  const _MockTarget(this.label);
  final String label;
}

class _MockLink {
  const _MockLink({
    required this.code,
    this.target = _MockTarget.tv,
    this.simulated = false,
  });

  final String code;
  final _MockTarget target;
  final bool simulated;

  String encode() => jsonEncode({
        'code': code,
        'target': target.name,
        'simulated': simulated,
      });

  static _MockLink? decode(String? value) {
    if (value == null) return null;
    try {
      final data = jsonDecode(value);
      if (data is! Map ||
          data['code'] is! String ||
          !RegExp(r'^\d{6}$').hasMatch(data['code'] as String) ||
          data['simulated'] is! bool) {
        return null;
      }
      final targets = _MockTarget.values.where((t) => t.name == data['target']);
      if (targets.isEmpty) return null;
      return _MockLink(
        code: data['code'] as String,
        target: targets.first,
        simulated: data['simulated'] as bool,
      );
    } on FormatException {
      return null;
    }
  }
}
