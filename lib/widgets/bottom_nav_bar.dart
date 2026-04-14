import 'package:flutter/material.dart';
import '../utils/app_colors.dart';

class BottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const BottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _NavItem(
            icon      : Icons.home_rounded,
            label     : 'Home',
            isSelected: currentIndex == 0,
            onTap     : () => onTap(0),
          ),
          _NavItem(
            icon      : Icons.receipt_long_rounded,
            label     : 'Transactions',
            isSelected: currentIndex == 1,
            onTap     : () => onTap(1),
          ),
          const SizedBox(width: 48), // space for FAB
          _NavItem(
            icon      : Icons.pie_chart_rounded,
            label     : 'Budget',
            isSelected: currentIndex == 3,
            onTap     : () => onTap(3),
          ),
          _NavItem(
            icon      : Icons.person_rounded,
            label     : 'Profile',
            isSelected: currentIndex == 4,
            onTap     : () => onTap(4),
          ),
        ],
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData     icon;
  final String       label;
  final bool         isSelected;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = isSelected ? AppColors.accent : AppColors.textHint;

    return Expanded(
      child: InkWell(
        onTap        : onTap,
        borderRadius : BorderRadius.circular(12),
        child        : AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding : const EdgeInsets.symmetric(vertical: 4),
          child   : Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children         : [
              Icon(icon, color: color, size: 24),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize  : 11,
                  fontWeight: isSelected
                      ? FontWeight.w600
                      : FontWeight.w400,
                  color     : color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
