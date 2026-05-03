import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'screens/observe_screen.dart';
import 'screens/projection_screen.dart';
import 'screens/locations_screen.dart';

void main() {
  runApp(const ZenithWeatherApp());
}

class ZenithWeatherApp extends StatelessWidget {
  const ZenithWeatherApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Zenith Weather',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFFFFFFF), // Lowest surface container
        colorScheme: const ColorScheme.light(
          primary: Color(0xFF000000),
          onPrimary: Color(0xFFFFFFFF),
          surface: Color(0xFFFDF8F8),
          onSurface: Color(0xFF1C1B1B),
          outline: Color(0xFF747878),
          outlineVariant: Color(0xFFC4C7C7),
          surfaceContainerHighest: Color(0xFFE5E2E1),
        ),
        textTheme: TextTheme(
          displayLarge: GoogleFonts.newsreader(
            fontSize: 120,
            fontWeight: FontWeight.w700,
            height: 100 / 120,
            letterSpacing: -120 * 0.05,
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
        ),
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

  final List<Widget> _screens = [
    const ObserveScreen(),
    const ProjectionScreen(),
    const LocationsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: Text(
          'ETHEREAL MONO',
          style: GoogleFonts.newsreader(
            fontSize: 32, // Adjusted for app bar
            fontStyle: FontStyle.italic,
            fontWeight: FontWeight.w500,
            color: Colors.black,
            letterSpacing: -1.5,
          ),
        ),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.menu, color: Colors.black),
          onPressed: () {},
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search, color: Colors.black),
            onPressed: () {},
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(0.5),
          child: Container(
            color: Colors.black,
            height: 0.5,
          ),
        ),
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(
            top: BorderSide(color: Colors.black, width: 0.5),
          ),
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (index) {
            setState(() {
              _currentIndex = index;
            });
          },
          backgroundColor: Colors.white,
          selectedItemColor: Colors.black,
          unselectedItemColor: Colors.grey,
          showSelectedLabels: true,
          showUnselectedLabels: true,
          selectedLabelStyle: GoogleFonts.manrope(
            fontSize: 11,
            fontWeight: FontWeight.w300,
            letterSpacing: 2.2,
          ),
          unselectedLabelStyle: GoogleFonts.manrope(
            fontSize: 11,
            fontWeight: FontWeight.w300,
            letterSpacing: 2.2,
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
