import 'package:flutter/material.dart';
import '../config/constants.dart';
import 'chat_screen.dart';
import 'contract_screen.dart';
import 'laws_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _currentIndex = 0;

  final List<Widget> _screens = const [
    ChatScreen(),
    ContractScreen(),
    LawsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.accentGold.withValues(alpha: 0.2),
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline, color: AppColors.textSecondary),
            selectedIcon: Icon(Icons.chat_bubble, color: AppColors.accentGold),
            label: 'Legal Chat',
          ),
          NavigationDestination(
            icon: Icon(Icons.description_outlined, color: AppColors.textSecondary),
            selectedIcon: Icon(Icons.description, color: AppColors.accentGold),
            label: 'Contracts',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined, color: AppColors.textSecondary),
            selectedIcon: Icon(Icons.menu_book, color: AppColors.accentGold),
            label: 'Law Library',
          ),
        ],
      ),
    );
  }
}
