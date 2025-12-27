import 'package:flutter/material.dart';
import 'package:yourturn/screens/auth/login_screen.dart';
import 'package:yourturn/screens/auth/register_screen.dart';
import 'package:yourturn/screens/main_tabs_screen.dart';
import 'package:yourturn/screens/landing_screen.dart';


void main() {
  runApp(const YourTurnApp());
}

class YourTurnApp extends StatelessWidget {
  const YourTurnApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'YourTurn',
      theme: ThemeData(
        // Оставим общую тему для красоты
        primarySwatch: Colors.deepPurple,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: Colors.black,
        cardColor: Colors.grey[900],
        colorScheme: const ColorScheme.dark(
          primary: Colors.deepPurpleAccent,
          secondary: Colors.tealAccent,
        ),
      ),
      // Запускаем сразу главные вкладки
      initialRoute: '/home', 
      routes: {
        '/': (context) => const LandingScreen(),
        '/login': (context) => const LoginScreen(), // (Теперь без конфликта)
        '/register': (context) => const RegisterScreen(),
        '/home': (context) => const MainTabsScreen(),
      },
    );
  }
}
