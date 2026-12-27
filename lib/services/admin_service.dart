import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class AdminMedia {
  const AdminMedia({
    required this.title,
    required this.category,
    required this.poster,
    required this.url,
    required this.description,
    required this.isSeries,
    required this.featured,
  });

  final String title;
  final String category;
  final String poster;
  final String url;
  final String description;
  final bool isSeries;
  final bool featured;

  AdminMedia withoutFeatured() => AdminMedia(
        title: title,
        category: category,
        poster: poster,
        url: url,
        description: description,
        isSeries: isSeries,
        featured: false,
      );

  factory AdminMedia.fromJson(Map<String, dynamic> json) => AdminMedia(
        title: json['title'] as String,
        category: json['category'] as String,
        poster: json['poster'] as String,
        url: json['url'] as String,
        description: json['description'] as String,
        isSeries: json['isSeries'] as bool,
        featured: json['featured'] as bool,
      );

  Map<String, Object> toJson() => {
        'title': title,
        'category': category,
        'poster': poster,
        'url': url,
        'description': description,
        'isSeries': isSeries,
        'featured': featured,
      };
}

class AdminService {
  static const _pinKey = 'admin_pin_v1';
  static const _mediaKey = 'admin_media_v1';
  static const _announcementKey = 'admin_announcement_v1';

  static Future<bool> checkPin(String pin) async {
    final prefs = await SharedPreferences.getInstance();
    return pin == (prefs.getString(_pinKey) ?? '1453');
  }

  static Future<void> setPin(String pin) async {
    if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
      throw const FormatException('PIN 4 rakam olmalı.');
    }
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(_pinKey, pin)) throw StateError('PIN kaydedilemedi.');
  }

  static Future<List<AdminMedia>> loadMedia() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_mediaKey);
    if (raw == null) return [];
    return (jsonDecode(raw) as List<dynamic>)
        .map((item) => AdminMedia.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  static Future<void> saveMedia(List<AdminMedia> media) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(
      _mediaKey,
      jsonEncode(media.map((item) => item.toJson()).toList()),
    )) {
      throw StateError('İçerik kaydedilemedi.');
    }
  }

  static Future<String> loadAnnouncement() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_announcementKey) ?? '';
  }

  static Future<void> saveAnnouncement(String text) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(_announcementKey, text)) {
      throw StateError('Duyuru kaydedilemedi.');
    }
  }
}
