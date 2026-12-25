import 'package:material_ui/material_ui.dart';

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
    final screens = [
      AdminDashboardScreen(
        onNavigateTab: (tab) => setState(() => _index = tab),
      ),
      const DailyCashBookScreen(),
      const AllExpensesScreen(),
      const CompanyReportsScreen(),
      _AdminMoreHub(onNavigateTab: (tab) => setState(() => _index = tab)),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book),
            label: 'Cash Book',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Expenses',
          ),
          NavigationDestination(
            icon: Icon(Icons.analytics_outlined),
            selectedIcon: Icon(Icons.analytics),
            label: 'Reports',
          ),
          NavigationDestination(
            icon: Icon(Icons.grid_view_outlined),
            selectedIcon: Icon(Icons.grid_view),
            label: 'Manage',
          ),
        ],
      ),
    );
  }
}

class _AdminMoreHub extends StatelessWidget {
  final ValueChanged<int> onNavigateTab;

  const _AdminMoreHub({required this.onNavigateTab});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = [
      (
        icon: Icons.people_outline,
        title: 'User Management',
        subtitle: 'Add, edit, deactivate employees & view histories',
        color: const Color(0xFF0F4C81),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const UserManagementScreen()),
        ),
      ),
      (
        icon: Icons.category_outlined,
        title: 'Categories',
        subtitle: 'Manage dynamic expense categories',
        color: const Color(0xFF0D9488),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const CategoriesScreen()),
        ),
      ),
      (
        icon: Icons.autorenew_outlined,
        title: 'Recurring Expenses',
        subtitle: 'Automated daily, weekly, monthly & yearly bills',
        color: const Color(0xFF7C3AED),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const RecurringExpensesScreen()),
        ),
      ),
      (
        icon: Icons.settings_outlined,
        title: 'Admin Settings',
        subtitle: 'Company profile, currency, theme & password',
        color: const Color(0xFF475569),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const AdminSettingsScreen()),
        ),
      ),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Administration')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final item in items) ...[
            Card(
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: item.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(item.icon, color: item.color),
                ),
                title: Text(
                  item.title,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(item.subtitle),
                trailing: const Icon(Icons.chevron_right),
                onTap: item.onTap,
              ),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}
