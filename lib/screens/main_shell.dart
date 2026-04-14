import 'package:flutter/material.dart';

import '../utils/app_colors.dart';
import '../utils/app_routes.dart';
import '../widgets/bottom_nav_bar.dart';

import 'home_dashboard_screen.dart';
import 'transactions_screen.dart';
import 'add_transaction_screen.dart';
import 'profile_rewards_screen.dart';
import 'transfer_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;

  // Budget (index 3) is intentionally a SizedBox placeholder here.
  // Tapping the Budget tab PUSHES it as a named route so its back button
  // always has a route to pop back to (no black-screen risk).
  final List<Widget> _screens = const [
    HomeDashboardScreen(),
    TransactionsScreen(),
    SizedBox(), // FAB slot
    SizedBox(), // Budget – navigated via push (see _onTabSelected)
    ProfileRewardsScreen(),
  ];

  void _onTabSelected(int index) {
    if (index == 2) return; // FAB slot
    if (index == 3) {
      // Push Budget as a standalone route so the back button always pops correctly
      Navigator.pushNamed(context, AppRoutes.budget);
      return;
    }
    setState(() => _currentIndex = index);
  }

  void _openMoneyActions() {
    showModalBottomSheet(
      context         : context,
      backgroundColor : Colors.white,
      shape           : const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width : 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color        : Colors.grey.shade300,
                  borderRadius : BorderRadius.circular(10),
                ),
              ),
              const Text(
                'Money Action',
                style: TextStyle(
                    fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 20),
              ListTile(
                leading: const Icon(Icons.add_card),
                title  : const Text('Add Transaction'),
                onTap  : () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const AddTransactionScreen()),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.swap_horiz),
                title  : const Text('Transfer Between Accounts'),
                onTap  : () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const TransferScreen()),
                  );
                },
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index   : _currentIndex,
        children: _screens,
      ),

      floatingActionButton: FloatingActionButton(
        onPressed      : _openMoneyActions,
        backgroundColor: AppColors.accent,
        elevation      : 6,
        shape          : const CircleBorder(),
        child          : const Icon(Icons.add, size: 28, color: Colors.white),
      ),
      floatingActionButtonLocation:
          FloatingActionButtonLocation.centerDocked,

      bottomNavigationBar: BottomAppBar(
        shape      : const CircularNotchedRectangle(),
        notchMargin: 8,
        elevation  : 12,
        color      : Colors.white,
        // ── Fix: constrain height so it never overflows ──────────────
        padding    : EdgeInsets.zero,
        child      : BottomNavBar(
          currentIndex: _currentIndex,
          onTap       : _onTabSelected,
        ),
      ),
    );
  }
}
