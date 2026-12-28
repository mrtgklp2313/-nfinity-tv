import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/admin_service.dart';

Future<bool> showAdminPinPrompt(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (_) => const _AdminPinDialog(),
  );
  return result ?? false;
}

class _AdminPinDialog extends StatefulWidget {
  const _AdminPinDialog();

  @override
  State<_AdminPinDialog> createState() => _AdminPinDialogState();
}

class _AdminPinDialogState extends State<_AdminPinDialog> {
  final _controller = TextEditingController();
  bool _incorrect = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Yönetici PIN'),
      content: TextField(
        controller: _controller,
        obscureText: true,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(4),
        ],
        decoration: InputDecoration(errorText: _incorrect ? 'Yanlış PIN' : null),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('İptal'),
        ),
        FilledButton(
          onPressed: () async {
            final valid = await AdminService.checkPin(_controller.text);
            if (!context.mounted) return;
            if (valid) {
              Navigator.pop(context, true);
            } else {
              setState(() => _incorrect = true);
            }
          },
          child: const Text('Giriş'),
        ),
      ],
    );
  }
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
      var media = await AdminService.loadMedia();
      if (media.any((item) => item.id == null || item.id!.isEmpty)) {
        media = media.map((item) => item.id == null || item.id!.isEmpty
            ? item.copyWith(id: AdminService.newMediaId())
            : item).toList();
        await AdminService.saveMedia(media);
      }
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
                    TextButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => _CatalogExport(media: media)),
                      ),
                      icon: const Icon(Icons.copy),
                      label: const Text('Katalog JSON kopyala'),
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
  late final _seasons = (widget.media?.seasons ?? [])
      .map(_SeasonFields.new).toList();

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

  String? _number(String? value, {bool optional = false}) {
    final text = value?.trim() ?? '';
    if (optional && text.isEmpty) return null;
    final number = int.tryParse(text);
    return number != null && number > 0 ? null : 'Pozitif bir sayı girin';
  }

  @override
  void dispose() {
    _title.dispose();
    _category.dispose();
    _poster.dispose();
    _url.dispose();
    _description.dispose();
    for (final season in _seasons) {
      season.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('İçeriği düzenle')),
      body: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
          children: [
            TextFormField(controller: _title, decoration: const InputDecoration(labelText: 'Başlık'), validator: _required),
            TextFormField(controller: _category, decoration: const InputDecoration(labelText: 'Kategori'), validator: _required),
            TextFormField(controller: _poster, decoration: const InputDecoration(labelText: 'Poster URL'), validator: (value) => _https(value, optional: true)),
            TextFormField(controller: _url, decoration: const InputDecoration(labelText: 'Yayın / YouTube URL'), validator: _https),
            TextFormField(controller: _description, decoration: const InputDecoration(labelText: 'Açıklama'), maxLines: 3),
            SwitchListTile(title: const Text('Dizi'), value: _isSeries, onChanged: (value) => setState(() => _isSeries = value)),
            if (_isSeries) ...[
              const Text('Sezonlar ve bölümler'),
              for (final season in _seasons) ...[
                const Divider(),
                TextFormField(
                  controller: season.number,
                  decoration: const InputDecoration(labelText: 'Sezon numarası'),
                  keyboardType: TextInputType.number,
                  validator: (value) {
                    final error = _number(value);
                    if (error != null) return error;
                    final number = int.parse(value!.trim());
                    return _seasons.where((s) => int.tryParse(s.number.text.trim()) == number).length > 1
                        ? 'Sezon numarası tekrar ediyor' : null;
                  },
                ),
                TextFormField(controller: season.title, decoration: const InputDecoration(labelText: 'Sezon adı (isteğe bağlı)')),
                for (final episode in season.episodes) ...[
                  TextFormField(
                    controller: episode.number,
                    decoration: const InputDecoration(labelText: 'Bölüm numarası'),
                    keyboardType: TextInputType.number,
                    validator: (value) {
                      final error = _number(value);
                      if (error != null) return error;
                      final number = int.parse(value!.trim());
                      return season.episodes.where((e) => int.tryParse(e.number.text.trim()) == number).length > 1
                          ? 'Bölüm numarası tekrar ediyor' : null;
                    },
                  ),
                  TextFormField(controller: episode.title, decoration: const InputDecoration(labelText: 'Bölüm adı'), validator: _required),
                  TextFormField(controller: episode.url, decoration: const InputDecoration(labelText: 'Bölüm yayın URL'), validator: _https),
                  TextFormField(controller: episode.thumbnail, decoration: const InputDecoration(labelText: 'Bölüm görsel URL (isteğe bağlı)'), validator: (value) => _https(value, optional: true)),
                  TextFormField(controller: episode.duration, decoration: const InputDecoration(labelText: 'Süre dakika (isteğe bağlı)'), keyboardType: TextInputType.number, validator: (value) => _number(value, optional: true)),
                  TextButton(
                    onPressed: () => setState(() {
                      season.episodes.remove(episode);
                      episode.dispose();
                    }),
                    child: const Text('Bölümü sil'),
                  ),
                ],
                TextButton(
                  onPressed: () => setState(() => season.episodes.add(_EpisodeFields())),
                  child: const Text('Bölüm ekle'),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    _seasons.remove(season);
                    season.dispose();
                  }),
                  child: const Text('Sezonu sil'),
                ),
              ],
              TextButton(
                onPressed: () => setState(() => _seasons.add(_SeasonFields.empty())),
                child: const Text('Sezon ekle'),
              ),
            ],
            SwitchListTile(title: const Text('Öne çıkan'), value: _featured, onChanged: (value) => setState(() => _featured = value)),
            FilledButton(
              onPressed: () {
                if (!_form.currentState!.validate()) return;
                final legacySeries = widget.media?.isSeries == true &&
                    widget.media!.seasons.isEmpty;
                if (_isSeries &&
                    ((_seasons.isEmpty && !legacySeries) ||
                        _seasons.any((s) => s.episodes.isEmpty))) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('Dizi için en az bir sezon ve her sezonda bir bölüm ekleyin.'),
                  ));
                  return;
                }
                Navigator.pop(context, AdminMedia(
                  id: widget.media?.id ?? AdminService.newMediaId(),
                  title: _title.text.trim(),
                  category: _category.text.trim(),
                  poster: _poster.text.trim(),
                  url: _url.text.trim(),
                  description: _description.text.trim(),
                  isSeries: _isSeries,
                  featured: _featured,
                  seasons: _isSeries ? _seasons.map((s) => s.toSeason()).toList() : const [],
                ));
              },
              child: const Text('Kaydet'),
            ),
          ],
          ),
        ),
      ),
    );
  }
}

class _EpisodeFields {
    _EpisodeFields([AdminEpisode? episode])
        : number = TextEditingController(text: episode?.number.toString() ?? ''),
          title = TextEditingController(text: episode?.title ?? ''),
          url = TextEditingController(text: episode?.streamUrl ?? ''),
          thumbnail = TextEditingController(text: episode?.thumbnail ?? ''),
          duration = TextEditingController(text: episode?.durationMinutes?.toString() ?? '');

    final TextEditingController number, title, url, thumbnail, duration;

    AdminEpisode toEpisode() => AdminEpisode(
          number: int.parse(number.text.trim()),
          title: title.text.trim(),
          streamUrl: url.text.trim(),
          thumbnail: thumbnail.text.trim(),
          durationMinutes: int.tryParse(duration.text.trim()),
        );

    void dispose() {
      number.dispose();
      title.dispose();
      url.dispose();
      thumbnail.dispose();
      duration.dispose();
    }
}

  class _SeasonFields {
    _SeasonFields(AdminSeason season)
        : number = TextEditingController(text: season.number.toString()),
          title = TextEditingController(text: season.title),
          episodes = season.episodes.map(_EpisodeFields.new).toList();

    _SeasonFields.empty()
        : number = TextEditingController(),
          title = TextEditingController(),
          episodes = [];

    final TextEditingController number, title;
    final List<_EpisodeFields> episodes;

    AdminSeason toSeason() => AdminSeason(
          number: int.parse(number.text.trim()),
          title: title.text.trim(),
          episodes: episodes.map((e) => e.toEpisode()).toList(),
        );

    void dispose() {
      number.dispose();
      title.dispose();
      for (final episode in episodes) {
        episode.dispose();
      }
    }
}

  class _CatalogExport extends StatefulWidget {
    const _CatalogExport({required this.media});
    final List<AdminMedia> media;

    @override
    State<_CatalogExport> createState() => _CatalogExportState();
  }

  class _CatalogExportState extends State<_CatalogExport> {
    final _source = TextEditingController();
    bool _loading = true;
    bool _bundled = false;
    bool _failed = false;

    @override
    void initState() {
      super.initState();
      _load();
    }

    Future<void> _load() async {
      try {
        final result = await AdminService.loadCatalogSource();
        if (!mounted) return;
        setState(() {
          _source.text = result.json;
          _bundled = result.bundled;
          _loading = false;
        });
      } catch (_) {
        if (mounted) setState(() { _loading = false; _failed = true; });
      }
    }

    @override
    void dispose() {
      _source.dispose();
      super.dispose();
    }

    @override
    Widget build(BuildContext context) => Scaffold(
          appBar: AppBar(title: const Text('Katalog JSON')),
          body: _loading
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(_failed
                        ? 'Katalog yüklenemedi. Güncel katalog JSON içeriğini aşağıya yapıştırın.'
                        : _bundled
                            ? 'Uzak katalog yüklenemedi; cihazdaki eski kopya kullanılıyor. Veri kaybını önlemek için güncel katalog JSON içeriğini yapıştırın.'
                            : 'Güncel katalog yüklendi. Gerekirse kaynak JSON içeriğini değiştirin.'),
                    const Text('Kopyalanan JSON otomatik yayınlanmaz. Silinen yerel içerikler kaynak katalogdan otomatik silinmez.'),
                    TextField(
                      controller: _source,
                      minLines: 8,
                      maxLines: 18,
                      decoration: const InputDecoration(labelText: 'Kaynak katalog JSON'),
                    ),
                    FilledButton.icon(
                      onPressed: () async {
                        try {
                          final json = AdminService.exportCatalog(_source.text, widget.media);
                          await Clipboard.setData(ClipboardData(text: json));
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Katalog JSON kopyalandı.')),
                          );
                        } catch (_) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Katalog JSON geçersiz veya kopyalanamadı.')),
                          );
                        }
                      },
                      icon: const Icon(Icons.copy),
                      label: const Text('JSON kopyala'),
                    ),
                  ],
                ),
        );
  }
