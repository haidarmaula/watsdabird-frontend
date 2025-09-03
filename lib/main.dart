import 'package:flutter/material.dart';
import 'package:watsdabird/features/record/view/record_page.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'WatsdaBird',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.teal,
        fontFamily: 'Roboto',
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'WatsdaBird',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'import') {
                RecordPage.importAudioCallback?.call();
              } else if (value == 'delete') {
                RecordPage.enterDeleteModeCallback?.call();
              }
            },
            itemBuilder:
                (context) => const [
                  PopupMenuItem(value: 'import', child: Text('Impor Audio')),
                  PopupMenuItem(value: 'delete', child: Text('Hapus Audio')),
                ],
          ),
        ],
      ),
      body: const RecordPage(),
    );
  }
}
