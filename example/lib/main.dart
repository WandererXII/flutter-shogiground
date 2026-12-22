import 'package:material_ui/material_ui.dart';

import 'editor_page.dart';
import 'play_page.dart';
import 'premoves_page.dart';
import 'settings.dart';
import 'thumbnails_page.dart';

void main() {
  runApp(const ExampleApp());
}

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Shogiground example',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.brown, brightness: Brightness.dark),
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final pages = <(String, String, IconData, Widget Function())>[
      (
        'Play',
        'A full game of any variant, for both sides',
        Icons.grid_on,
        PlayPage.new
      ),
      (
        'Premoves',
        'Play against a slow random mover',
        Icons.fast_forward,
        PremovesPage.new
      ),
      (
        'Editor',
        'Set up a position and copy its SFEN',
        Icons.edit,
        EditorPage.new
      ),
      (
        'Thumbnails',
        'Many static boards in a list',
        Icons.apps,
        ThumbnailsPage.new
      ),
      (
        'Settings',
        'Theme, pieces and behaviour of the boards',
        Icons.settings,
        SettingsPage.new
      ),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Shogiground example')),
      body: ListView(
        children: [
          for (final (title, subtitle, icon, page) in pages)
            ListTile(
              leading: Icon(icon),
              title: Text(title),
              subtitle: Text(subtitle),
              onTap: () => Navigator.of(context)
                  .push(MaterialPageRoute<void>(builder: (_) => page())),
            ),
        ],
      ),
    );
  }
}
