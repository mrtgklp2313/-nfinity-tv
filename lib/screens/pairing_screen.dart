import 'package:flutter/material.dart';

class PairingScreen extends StatelessWidget {
  const PairingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('TV / Masaüstü bağlantısı')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Icon(
            Icons.devices_outlined,
            size: 64,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(height: 20),
          Text(
            'Bağlantı şu anda kullanılamıyor',
            style: theme.textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          const Text(
            'Bu uygulamada cihaz eşleştirme ve senkronizasyon için bir '
            'sunucu bulunmuyor. TV veya masaüstü cihazınızı buradan '
            'bağlayamazsınız.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Eşleştirme kodu ve QR kodu kullanılamaz. '
                'Sonra İzle listeniz bu cihazda saklanır ve diğer '
                'cihazlarla senkronize edilmez.',
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
