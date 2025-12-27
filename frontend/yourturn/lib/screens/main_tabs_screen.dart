// lib/screens/main_tabs_screen.dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:yourturn/screens/tab_choice/choice_screen.dart';
import 'package:yourturn/screens/tab_profile/profile_screen.dart';
import 'package:yourturn/screens/tab_chats/chats_split_screen.dart';
import 'package:yourturn/utils/app_colors.dart';

class MainTabsScreen extends StatefulWidget {
  const MainTabsScreen({super.key});

  @override
  State<MainTabsScreen> createState() => _MainTabsScreenState();
}

class _MainTabsScreenState extends State<MainTabsScreen> {
  int _selectedIndex = 0;
  bool _isLoadingUser = true;

  // Список наших "окон" (без ленты, добавлены чаты)
  late final List<Widget> _widgetOptions = [
    const ChoiceScreen(),
    const ChatsSplitScreen(),
    const ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    // Временный пропуск аутентификации для просмотра главных вкладок
    setState(() {
      _isLoadingUser = false;
    });
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  // Виджет логотипа приложения (как в auth экранах)
  Widget _buildAppLogo() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.favorite, 
          color: primaryColor, 
          size: 32,
        ),
        const SizedBox(width: 8),
        ShaderMask(
          shaderCallback: (Rect bounds) {
            return const LinearGradient(
              colors: [primaryColor, secondaryColor],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ).createShader(bounds);
          },
          child: Text(
            'YourTurn',
            style: GoogleFonts.poppins(
              fontSize: 24, 
              fontWeight: FontWeight.bold,
              color: Colors.white, 
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingUser) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(
            color: primaryColor,
          ),
        ),
      );
    }

    final backgroundGradient = LinearGradient(
      begin: Alignment.topLeft, 
      end: Alignment.bottomRight, 
      colors: const [
        Colors.white, 
        pageStartColor, 
        pageEndColor
      ],
      stops: const [0.0, 0.5, 1.0], 
    );

    return Scaffold(
      backgroundColor: Colors.white,
      body: Container(
        decoration: BoxDecoration(
          gradient: backgroundGradient,
        ),
        child: Column(
          children: [
            // Навигационная панель сверху (как в auth экранах)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16), 
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: borderColor, width: 1)), 
                color: Colors.white,
              ),
              child: SafeArea(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildAppLogo(),
                  ],
                ),
              ),
            ),
            
            // Основной контент
            // Используем IndexedStack для сохранения состояния виджетов при переключении вкладок
            Expanded(
              child: IndexedStack(
                index: _selectedIndex,
                children: _widgetOptions,
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(
            top: BorderSide(color: borderColor, width: 1),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: BottomNavigationBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          type: BottomNavigationBarType.fixed,
          items: const <BottomNavigationBarItem>[
            BottomNavigationBarItem(
              icon: Icon(Icons.compare_arrows),
              activeIcon: Icon(Icons.compare_arrows),
              label: 'Выбор',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.chat_bubble_outline),
              activeIcon: Icon(Icons.chat_bubble),
              label: 'Чаты',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.person),
              activeIcon: Icon(Icons.person),
              label: 'Профиль',
            ),
          ],
          currentIndex: _selectedIndex,
          selectedItemColor: primaryColor,
          unselectedItemColor: const Color(0xFF9CA3AF),
          selectedLabelStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
          unselectedLabelStyle: const TextStyle(
            fontWeight: FontWeight.w500,
            fontSize: 12,
          ),
          onTap: _onItemTapped,
        ),
      ),
    );
  }
}