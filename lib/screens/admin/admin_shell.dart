import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import 'admin_dashboard_screen.dart';
import 'admin_settings_screen.dart';
import 'all_expenses_screen.dart';
import 'categories_screen.dart';
import 'company_reports_screen.dart';
import 'daily_cash_book_screen.dart';
import 'recurring_expenses_screen.dart';
import 'user_management_screen.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({super.key});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screens = [
      AdminDashboardScreen(onNavigateTab: (tab) => setState(() => _index = tab)),
      const DailyCashBookScreen(),
      const AllExpensesScreen(),
      const CompanyReportsScreen(),
      const _AdminMoreHub(),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: screens),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            ),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book_rounded),
              label: 'Cash Book',
            ),
            NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined),
              selectedIcon: Icon(Icons.receipt_long_rounded),
              label: 'Expenses',
            ),
            NavigationDestination(
              icon: Icon(Icons.bar_chart_outlined),
              selectedIcon: Icon(Icons.bar_chart_rounded),
              label: 'Reports',
            ),
            NavigationDestination(
              icon: Icon(Icons.grid_view_outlined),
              selectedIcon: Icon(Icons.grid_view_rounded),
              label: 'More',
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminMoreHub extends StatelessWidget {
  const _AdminMoreHub();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = [
      (
        icon: Icons.people_outline,
        title: 'Employees',
        subtitle: 'Add, edit, deactivate accounts & history',
        screen: const UserManagementScreen(),
      ),
      (
        icon: Icons.category_outlined,
        title: 'Categories',
        subtitle: 'Manage dynamic expense categories',
        screen: const CategoriesScreen(),
      ),
      (
        icon: Icons.autorenew_outlined,
        title: 'Recurring Expenses',
        subtitle: 'Automated daily, weekly, monthly & yearly bills',
        screen: const RecurringExpensesScreen(),
      ),
      (
        icon: Icons.settings_outlined,
        title: 'Settings',
        subtitle: 'Company details, currency, theme & password',
        screen: const AdminSettingsScreen(),
      ),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          SurfaceGroup(
            children: [
              for (final item in items)
                ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(item.icon,
                        size: 20, color: theme.colorScheme.primary),
                  ),
                  title: Text(
                    item.title,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    item.subtitle,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right, size: 20),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => item.screen),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
