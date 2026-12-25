import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PrimeScreen extends StatelessWidget {
  const PrimeScreen({super.key});

  Future<void> _activate(BuildContext context, String plan) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isPrime', true);
    await prefs.setString('primePlan', plan);
    if (!context.mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Infinity TV Prime')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Icon(Icons.workspace_premium,
              size: 72, color: Color(0xFFFFD54F)),
          const SizedBox(height: 12),
          Text(
            'Prime ayrıcalıkları',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          const Text(
            'Reklamsız izleme ve Data Saver modu',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          _PrimePlanCard(
            title: 'Aylık',
            price: '59,90 TL',
            subtitle: 'Her ay',
            onTap: () => _activate(context, 'monthly'),
          ),
          const SizedBox(height: 12),
          _PrimePlanCard(
            title: 'Yıllık',
            price: '499,90 TL',
            subtitle: 'Yılda',
            recommended: true,
            onTap: () => _activate(context, 'yearly'),
          ),
        ],
      ),
    );
  }
}

class _PrimePlanCard extends StatelessWidget {
  const _PrimePlanCard({
    required this.title,
    required this.price,
    required this.subtitle,
    required this.onTap,
    this.recommended = false,
  });

  final String title;
  final String price;
  final String subtitle;
  final VoidCallback onTap;
  final bool recommended;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: recommended ? const Color(0xFF302E50) : null,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(price, style: Theme.of(context).textTheme.titleMedium),
            const Text('Prime planı'),
          ],
        ),
        onTap: onTap,
      ),
    );
  }
}
