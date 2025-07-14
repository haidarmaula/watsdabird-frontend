import 'package:flutter/material.dart';
import 'package:watsdabird/features/record/view/record_page.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'watsdabird',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
      ),
      home: const MyHomePage(title: 'watsdabird'),
    );
  }
}

class MyHomePage extends StatefulWidget {
  final String title;

  const MyHomePage({super.key, required this.title});

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  int _selectedIndex = 0;

  static final List<Widget> _pages = <Widget>[
    RecordPage(),
    Center(child: Text("Halaman 2")),
    Center(child: Text("Halaman 3")),
  ];

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: Text(widget.title),
      ),
      body: _pages[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: _onItemTapped,
        items: const [
          BottomNavigationBarItem(
            label: 'Rekam',
            icon: Icon(Icons.mic_none_outlined),
          ),
          BottomNavigationBarItem(
            label: 'Daftar Audio',
            icon: Icon(Icons.audio_file_outlined),
          ),
          BottomNavigationBarItem(
            label: 'Hasil',
            icon: Icon(Icons.summarize_outlined),
          ),
        ],
      ),
    );
  }
}
