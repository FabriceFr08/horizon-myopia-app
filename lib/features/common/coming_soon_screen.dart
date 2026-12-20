import 'package:flutter/material.dart';

class ComingSoonItem {
  const ComingSoonItem(this.icon, this.label, this.stage);
  final IconData icon;
  final String label;
  final String stage;
}

/// Liste des fonctionnalités prévues dans les étapes suivantes.
class ComingSoonScreen extends StatelessWidget {
  const ComingSoonScreen({super.key, required this.title, required this.items});

  final String title;
  final List<ComingSoonItem> items;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final item in items)
            Card(
              child: ListTile(
                leading: Icon(item.icon),
                title: Text(item.label),
                subtitle: Text('Bientôt disponible · ${item.stage}'),
                enabled: false,
              ),
            ),
        ],
      ),
    );
  }
}
