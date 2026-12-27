import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/admin_service.dart';

Future<bool> showAdminPinPrompt(BuildContext context) async {
  final controller = TextEditingController();
  var incorrect = false;
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: const Text('Yönetici PIN'),
        content: TextField(
          controller: controller,
          obscureText: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
          decoration: InputDecoration(errorText: incorrect ? 'Yanlış PIN' : null),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('İptal')),
          FilledButton(
            onPressed: () async {
              final valid = await AdminService.checkPin(controller.text);
              if (!context.mounted) return;
              if (valid) {
                Navigator.pop(context, true);
              } else {
                setState(() => incorrect = true);
              }
            },
            child: const Text('Giriş'),
          ),
        ],
      ),
    ),
  );
  controller.dispose();
  return result ?? false;
}

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  final _announcement = TextEditingController();
  List<AdminMedia>? _media;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final media = await AdminService.loadMedia();
      final announcement = await AdminService.loadAnnouncement();
      if (!mounted) return;
      setState(() {
        _media = media;
        _announcement.text = announcement;
        _failed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _saveMedia(List<AdminMedia> media) async {
    try {
      await AdminService.saveMedia(media);
      if (mounted) setState(() => _media = media);
    } catch (_) {
      _error();
    }
  }

  void _error() {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kaydedilemedi. Tekrar deneyin.')),
      );
    }
  }

  Future<void> _editMedia([int? index]) async {
    final old = index == null ? null : _media![index];
    final result = await Navigator.of(context).push<AdminMedia>(
      MaterialPageRoute(builder: (_) => _MediaEditor(media: old)),
    );
    if (result == null || !mounted) return;
    final updated = _media!
        .map((item) => result.featured ? item.withoutFeatured() : item)
        .toList();
    if (index == null) {
      updated.add(result);
    } else {
      updated[index] = result;
    }
    await _saveMedia(updated);
  }

  Future<void> _changePin() async {
    final form = GlobalKey<FormState>();
    final pin = TextEditingController();
    final confirm = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('PIN değiştir'),
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: pin,
                obscureText: true,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
                decoration: const InputDecoration(labelText: 'Yeni PIN'),
                validator: (value) => RegExp(r'^\d{4}$').hasMatch(value ?? '') ? null : '4 rakam girin',
              ),
              TextFormField(
                controller: confirm,
                obscureText: true,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
                decoration: const InputDecoration(labelText: 'Yeni PIN tekrar'),
                validator: (value) => value == pin.text ? null : 'PIN eşleşmiyor',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('İptal')),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(context, pin.text);
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
    pin.dispose();
    confirm.dispose();
    if (result == null) return;
    try {
      await AdminService.setPin(result);
    } catch (_) {
      _error();
    }
  }

  @override
  void dispose() {
    _announcement.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = _media;
    return Scaffold(
      appBar: AppBar(title: const Text('Yönetici Paneli')),
      body: _failed
          ? Center(child: TextButton(onPressed: _load, child: const Text('Yüklenemedi · Tekrar dene')))
          : media == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const Text('Değişiklikler yalnızca bu cihazda saklanır.'),
                    TextButton(onPressed: _changePin, child: const Text('PIN değiştir')),
                    TextField(
                      controller: _announcement,
                      maxLines: 3,
                      decoration: const InputDecoration(labelText: 'Duyuru'),
                    ),
                    FilledButton(
                      onPressed: () async {
                        try {
                          await AdminService.saveAnnouncement(_announcement.text.trim());
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Duyuru yayınlandı.')),
                            );
                          }
                        } catch (_) {
                          _error();
                        }
                      },
                      child: const Text('Duyuruyu yayınla'),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => _editMedia(),
                      icon: const Icon(Icons.add),
                      label: const Text('İçerik ekle'),
                    ),
                    for (var index = 0; index < media.length; index++)
                      ListTile(
                        title: Text(media[index].title),
                        subtitle: Text(media[index].category),
                        onTap: () => _editMedia(index),
                        trailing: IconButton(
                          tooltip: 'Sil',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            final confirmed = await showDialog<bool>(
                              context: context,
                              builder: (context) => AlertDialog(
                                title: Text('${media[index].title} silinsin mi?'),
                                actions: [
                                  TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('İptal')),
                                  FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sil')),
                                ],
                              ),
                            );
                            if (confirmed == true && mounted) {
                              final updated = List<AdminMedia>.of(media)..removeAt(index);
                              await _saveMedia(updated);
                            }
                          },
                        ),
                      ),
                  ],
                ),
    );
  }
}

class _MediaEditor extends StatefulWidget {
  const _MediaEditor({this.media});
  final AdminMedia? media;

  @override
  State<_MediaEditor> createState() => _MediaEditorState();
}

class _MediaEditorState extends State<_MediaEditor> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.media?.title);
  late final _category = TextEditingController(text: widget.media?.category);
  late final _poster = TextEditingController(text: widget.media?.poster);
  late final _url = TextEditingController(text: widget.media?.url);
  late final _description = TextEditingController(text: widget.media?.description);
  late bool _isSeries = widget.media?.isSeries ?? false;
  late bool _featured = widget.media?.featured ?? false;

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Bu alan gerekli' : null;

  String? _https(String? value, {bool optional = false}) {
    final text = value?.trim() ?? '';
    if (optional && text.isEmpty) return null;
    final uri = Uri.tryParse(text);
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty
        ? null
        : 'Geçerli bir HTTPS adresi girin';
  }

  @override
  void dispose() {
    _title.dispose();
    _category.dispose();
    _poster.dispose();
    _url.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('İçeriği düzenle')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(controller: _title, decoration: const InputDecoration(labelText: 'Başlık'), validator: _required),
            TextFormField(controller: _category, decoration: const InputDecoration(labelText: 'Kategori'), validator: _required),
            TextFormField(controller: _poster, decoration: const InputDecoration(labelText: 'Poster URL'), validator: (value) => _https(value, optional: true)),
            TextFormField(controller: _url, decoration: const InputDecoration(labelText: 'Yayın / YouTube URL'), validator: _https),
            TextFormField(controller: _description, decoration: const InputDecoration(labelText: 'Açıklama'), maxLines: 3),
            SwitchListTile(title: const Text('Dizi'), value: _isSeries, onChanged: (value) => setState(() => _isSeries = value)),
            SwitchListTile(title: const Text('Öne çıkan'), value: _featured, onChanged: (value) => setState(() => _featured = value)),
            FilledButton(
              onPressed: () {
                if (!_form.currentState!.validate()) return;
                Navigator.pop(context, AdminMedia(
                  title: _title.text.trim(),
                  category: _category.text.trim(),
                  poster: _poster.text.trim(),
                  url: _url.text.trim(),
                  description: _description.text.trim(),
                  isSeries: _isSeries,
                  featured: _featured,
                ));
              },
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
  }
}
