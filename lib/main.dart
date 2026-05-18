import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import 'providers/theme_provider.dart';
import 'providers/location_provider.dart';
import 'screens/observe_screen.dart';
import 'screens/projection_screen.dart';
import 'screens/locations_screen.dart';
import 'screens/radar_screen.dart';

void main() {
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => LocationProvider()),
      ],
      child: const EtherealWeatherApp(),
    ),
  );
}

class EtherealWeatherApp extends StatelessWidget {
  const EtherealWeatherApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();

    final textTheme = TextTheme(
      displayLarge: GoogleFonts.newsreader(
        fontSize: 104,
        fontWeight: FontWeight.w700,
        height: 92 / 104,
        letterSpacing: 0,
      ),
      displayMedium: GoogleFonts.newsreader(
        fontSize: 48,
        fontWeight: FontWeight.w600,
        height: 52 / 48,
      ),
      displaySmall: GoogleFonts.newsreader(
        fontSize: 32,
        fontWeight: FontWeight.w500,
        height: 36 / 32,
      ),
      bodyLarge: GoogleFonts.manrope(
        fontSize: 24,
        fontWeight: FontWeight.w600,
        height: 32 / 24,
        letterSpacing: 24 * 0.02,
      ),
      bodyMedium: GoogleFonts.manrope(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        height: 24 / 16,
      ),
      labelSmall: GoogleFonts.manrope(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        height: 16 / 12,
        letterSpacing: 12 * 0.1,
      ),
    );

    return MaterialApp(
      title: 'Ethereal Weather',
      debugShowCheckedModeBanner: false,
      themeMode: themeProvider.themeMode,
      theme: ThemeData(
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFFDF8F8),
        colorScheme: const ColorScheme.light(
          primary: Color(0xFF1C1B1B),
          onPrimary: Color(0xFFFFFFFF),
          secondary: Color(0xFF5F5E5E),
          onSecondary: Color(0xFFFFFFFF),
          surface: Color(0xFFFFFFFF),
          onSurface: Color(0xFF1C1B1B),
          onSurfaceVariant: Color(0xFF444748),
          outline: Color(0xFF747878),
          outlineVariant: Color(0xFFC4C7C7),
          surfaceContainerHighest: Color(0xFFE5E2E1),
        ),
        dividerTheme: const DividerThemeData(color: Color(0xFFC4C7C7)),
        textTheme: textTheme,
      ),
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF111111),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFF4F0EF),
          onPrimary: Color(0xFF1C1B1B),
          secondary: Color(0xFFC8C6C5),
          onSecondary: Color(0xFF1C1B1B),
          surface: Color(0xFF1C1B1B),
          onSurface: Color(0xFFF4F0EF),
          onSurfaceVariant: Color(0xFFC8C6C5),
          outline: Color(0xFF858383),
          outlineVariant: Color(0xFF474746),
          surfaceContainerHighest: Color(0xFF313030),
        ),
        dividerTheme: const DividerThemeData(color: Color(0xFF474746)),
        textTheme: textTheme,
      ),
      home: const MainNavigationScreen(),
    );
  }
}

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _currentIndex = 0;

  List<Widget> get _screens => [
    const ObserveScreen(),
    const ProjectionScreen(),
    const RadarScreen(),
    LocationsScreen(
      onLocationSelected: (location) {
        setState(() {
          _currentIndex = 0;
        });
      },
    ),
  ];

  Future<void> _handleSearch() async {
    String query = '';
    final result = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: Theme.of(context).colorScheme.surface,
          title: Text(
            'Search Any Location',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          content: TextField(
            autofocus: true,
            decoration: InputDecoration(
              hintText: 'e.g., London, Tokyo, Mumbai',
              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
            cursorColor: Theme.of(context).colorScheme.primary,
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
            onChanged: (val) => query = val,
            onSubmitted: (val) => Navigator.pop(context, val),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Cancel',
                style: TextStyle(color: Theme.of(context).colorScheme.primary),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, query),
              child: Text(
                'Search',
                style: TextStyle(color: Theme.of(context).colorScheme.primary),
              ),
            ),
          ],
        );
      },
    );

    if (result != null) {
      if (!mounted) return;

      if (result.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Please enter a city name'),
            backgroundColor: Theme.of(context).colorScheme.primary,
            duration: const Duration(seconds: 2),
          ),
        );
        return;
      }

      final colorScheme = Theme.of(context).colorScheme;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => Center(
          child: CircularProgressIndicator(color: colorScheme.primary),
        ),
      );

      final locProvider = context.read<LocationProvider>();
      final loc = await locProvider.searchAndSetCity(result);

      if (!mounted) return;

      Navigator.of(context).pop(); // pop loading dialog

      if (loc != null) {
        setState(() {
          _currentIndex = 0;
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Location not found'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  Future<void> _handleCurrentLocation() async {
    final colorScheme = Theme.of(context).colorScheme;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) =>
          Center(child: CircularProgressIndicator(color: colorScheme.primary)),
    );

    final loc = await context.read<LocationProvider>().useCurrentDeviceLocation(
      saveLocation: true,
    );

    if (!mounted) return;

    Navigator.of(context).pop();

    if (loc == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Turn on location permission to use current place'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 3),
        ),
      );
      return;
    }

    setState(() {
      _currentIndex = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.read<ThemeProvider>();
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        surfaceTintColor: Colors.transparent,
        title: Text(
          'ETHEREAL',
          style: GoogleFonts.newsreader(
            fontSize: 28,
            fontStyle: FontStyle.italic,
            fontWeight: FontWeight.w500,
            color: colorScheme.primary,
            letterSpacing: 0,
          ),
        ),
        centerTitle: true,
        leading: IconButton(
          icon: Icon(
            themeProvider.isDarkMode ? Icons.light_mode : Icons.dark_mode,
            color: colorScheme.primary,
          ),
          onPressed: () => themeProvider.toggleTheme(),
        ),
        actions: [
          IconButton(
            tooltip: 'Use current location',
            icon: Icon(Icons.my_location, color: colorScheme.primary),
            onPressed: _handleCurrentLocation,
          ),
          IconButton(
            tooltip: 'Search any location',
            icon: Icon(Icons.search, color: colorScheme.primary),
            onPressed: _handleSearch,
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(0.5),
          child: Container(color: colorScheme.primary, height: 0.5),
        ),
      ),
      body: IndexedStack(index: _currentIndex, children: _screens),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: colorScheme.primary, width: 0.5),
          ),
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (index) {
            setState(() {
              _currentIndex = index;
            });
          },
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          selectedItemColor: colorScheme.primary,
          unselectedItemColor: colorScheme.onSurfaceVariant,
          showSelectedLabels: true,
          showUnselectedLabels: true,
          selectedLabelStyle: GoogleFonts.manrope(
            fontSize: 10,
            fontWeight: FontWeight.w300,
            letterSpacing: 1.2,
          ),
          unselectedLabelStyle: GoogleFonts.manrope(
            fontSize: 10,
            fontWeight: FontWeight.w300,
            letterSpacing: 1.2,
          ),
          items: const [
            BottomNavigationBarItem(
              icon: Padding(
                padding: EdgeInsets.only(bottom: 4.0),
                child: Icon(Icons.adjust),
              ),
              label: 'OBSERVE',
            ),
            BottomNavigationBarItem(
              icon: Padding(
                padding: EdgeInsets.only(bottom: 4.0),
                child: Icon(Icons.query_stats),
              ),
              label: 'PROJECTION',
            ),
            BottomNavigationBarItem(
              icon: Padding(
                padding: EdgeInsets.only(bottom: 4.0),
                child: Icon(Icons.radar),
              ),
              label: 'RADAR',
            ),
            BottomNavigationBarItem(
              icon: Padding(
                padding: EdgeInsets.only(bottom: 4.0),
                child: Icon(Icons.travel_explore),
              ),
              label: 'LOCATIONS',
            ),
          ],
        ),
      ),
    );
  }
}
