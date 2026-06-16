import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'services/ble_service.dart';
import 'services/location_service.dart';
import 'services/navigation_service.dart';
import 'screens/home_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const HapticNavApp());
}

class HapticNavApp extends StatelessWidget {
  const HapticNavApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => BleService()),
        ChangeNotifierProvider(create: (_) => LocationService()),
        ChangeNotifierProvider(create: (_) => NavigationService()),
      ],
      child: MaterialApp(
        title: 'HápticNav',
        debugShowCheckedModeBanner: false,
        themeMode: ThemeMode.dark,
        darkTheme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          colorScheme: const ColorScheme.dark(
            primary: Color(0xFF2E5496),
            secondary: Color(0xFF1F3864),
            surface: Color(0xFF121212),
          ),
          scaffoldBackgroundColor: const Color(0xFF121212),
          appBarTheme: const AppBarTheme(
            backgroundColor: Color(0xFF1F3864),
            foregroundColor: Colors.white,
            elevation: 0,
          ),
          textTheme: const TextTheme(
            bodyLarge: TextStyle(fontSize: 18, color: Colors.white),
            bodyMedium: TextStyle(fontSize: 16, color: Colors.white70),
            bodySmall: TextStyle(fontSize: 14, color: Colors.white54),
            titleLarge: TextStyle(fontSize: 24, color: Colors.white, fontWeight: FontWeight.bold),
            titleMedium: TextStyle(fontSize: 20, color: Colors.white, fontWeight: FontWeight.w600),
          ),
          bottomNavigationBarTheme: const BottomNavigationBarThemeData(
            backgroundColor: Color(0xFF1F3864),
            selectedItemColor: Colors.blueAccent,
            unselectedItemColor: Colors.white38,
          ),
        ),
        home: const HomeScreen(),
      ),
    );
  }
}
