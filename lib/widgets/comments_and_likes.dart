import 'dart:ui';

import 'package:flutter/material.dart';

class CommentsAndLikes extends StatefulWidget {
  const CommentsAndLikes({super.key});

  @override
  State<CommentsAndLikes> createState() => _CommentsAndLikesState();
}

class _CommentsAndLikesState extends State<CommentsAndLikes> {
  bool _liked = false;
  bool _isSpoiler = true;
  final _commentController = TextEditingController();
  final _comments = <String>[];

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Yorumlar & Beğeniler',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const Spacer(),
                IconButton(
                  tooltip: _liked ? 'Beğeniyi kaldır' : 'Beğen',
                  onPressed: () => setState(() => _liked = !_liked),
                  icon: Icon(
                    _liked ? Icons.favorite : Icons.favorite_border,
                    color: _liked ? Colors.redAccent : null,
                  ),
                ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Spoiler bulanıklaştır'),
              value: _isSpoiler,
              onChanged: (value) => setState(() => _isSpoiler = value),
            ),
            ImageFiltered(
              imageFilter: _isSpoiler
                  ? ImageFilter.blur(sigmaX: 8, sigmaY: 8)
                  : ImageFilter.blur(sigmaX: 0, sigmaY: 0),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white10,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _isSpoiler
                      ? 'Spoiler içeren örnek yorum (bulanık modu)'
                      : 'Spoiler içeren örnek yorum: Son sahne herkesi şaşırtıyor!',
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _commentController,
              decoration: const InputDecoration(
                labelText: 'Yorum ekle',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: () {
                  final comment = _commentController.text.trim();
                  if (comment.isEmpty) return;
                  setState(() {
                    _comments.add(comment);
                    _commentController.clear();
                  });
                },
                child: const Text('Gönder'),
              ),
            ),
            for (final comment in _comments) ListTile(title: Text(comment)),
          ],
        ),
      ),
    );
  }
}
