import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/charts.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/expense_card.dart';
import '../../models/report_models.dart';
import '../../providers/data_providers.dart';
import '../../providers/settings_provider.dart';
import '../../services/supabase_service.dart';
import '../shared/add_edit_expense_screen.dart';
import '../shared/expense_detail_screen.dart';
import 'admin_settings_screen.dart';
import 'categories_screen.dart';
import 'recurring_expenses_screen.dart';
import 'user_management_screen.dart';

class AdminDashboardScreen extends ConsumerWidget {
  final ValueChanged<int> onNavigateTab;

  const AdminDashboardScreen({super.key, required this.onNavigateTab});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currency = ref.watch(currencyProvider);
    final company = ref.watch(companySettingsProvider).value;
    final now = DateTime.now();
    final todayIso = AppDateUtils.toIsoDate(now);
    final cashBookAsync = ref.watch(dailyCashBookProvider(todayIso));
    final yearExpensesAsync = ref.watch(yearExpensesProvider(now.year));
    final profilesAsync = ref.watch(allProfilesProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              company?.companyName ?? 'Expensey Admin',
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            Text(
              'Admin Financial Dashboard • ${AppDateUtils.formatMedium(now)}',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.read(dataRefreshProvider.notifier).bump(),
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AdminSettingsScreen()),
            ),
          ),
        ],
      ),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: BoxDecoration(color: theme.colorScheme.primary),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  const Icon(Icons.account_balance_wallet, color: Colors.white, size: 34),
                  const SizedBox(height: 10),
                  Text(
                    company?.companyName ?? 'Expensey',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Text(
                    'Administrator Console',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.menu_book_outlined),
              title: const Text('Daily Cash Book'),
              onTap: () {
                Navigator.of(context).pop();
                onNavigateTab(1);
              },
            ),
            ListTile(
              leading: const Icon(Icons.people_outline),
              title: const Text('User Management'),
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const UserManagementScreen()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.category_outlined),
              title: const Text('Categories'),
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const CategoriesScreen()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.autorenew_outlined),
              title: const Text('Recurring Expenses'),
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const RecurringExpensesScreen()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.analytics_outlined),
              title: const Text('Company Reports'),
              onTap: () {
                Navigator.of(context).pop();
                onNavigateTab(3);
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: const Text('Admin Settings'),
              onTap: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AdminSettingsScreen()),
                );
              },
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'admin_add_expense_fab',
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => const AddEditExpenseScreen(isAdminMode: true),
          ),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Add Expense'),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.read(dataRefreshProvider.notifier).bump(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            // Today's Cash Book KPIs
            SectionHeader(
              title: "Today's Cash Position",
              actionLabel: 'Open Cash Book',
              onAction: () => onNavigateTab(1),
            ),
            const SizedBox(height: 8),
            cashBookAsync.when(
              loading: () => const Card(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ),
              error: (err, _) => ErrorStateView(
                message: SupabaseService.friendlyError(err),
                onRetry: () => ref.read(dataRefreshProvider.notifier).bump(),
              ),
              data: (cb) => GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 1.5,
                children: [
                  StatCard(
                    label: 'Opening Balance',
                    value: currency.format(cb.openingBalance),
                    icon: Icons.account_balance_outlined,
                    color: const Color(0xFF475569),
                    onTap: () => onNavigateTab(1),
                  ),
                  StatCard(
                    label: "Today's Income",
                    value: currency.format(cb.totalReceipts),
                    icon: Icons.arrow_downward,
                    color: const Color(0xFF15803D),
                    onTap: () => onNavigateTab(1),
                  ),
                  StatCard(
                    label: "Today's Expenses",
                    value: currency.format(cb.totalExpenses),
                    icon: Icons.arrow_upward,
                    color: const Color(0xFFDC2626),
                    subtitle: 'Cash: ${currency.format(cb.cashExpenses)}',
                    onTap: () => onNavigateTab(1),
                  ),
                  StatCard(
                    label: 'Closing Cash Balance',
                    value: currency.format(cb.closingCashBalance),
                    icon: Icons.savings_outlined,
                    color: theme.colorScheme.primary,
                    onTap: () => onNavigateTab(1),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Monthly / Yearly / Employees / Txns
            yearExpensesAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (err, _) => ErrorStateView(
                message: SupabaseService.friendlyError(err),
                onRetry: () => ref.read(dataRefreshProvider.notifier).bump(),
              ),
              data: (expenses) {
                final monthStart = AppDateUtils.startOfMonth(now);
                final monthExpenses =
                    expenses.where((e) => !e.expenseDate.isBefore(monthStart)).toList();
                final monthTotal =
                    monthExpenses.fold<double>(0, (s, e) => s + e.amount);
                final yearTotal = expenses.fold<double>(0, (s, e) => s + e.amount);
                final activeEmployees = profilesAsync.value
                        ?.where((p) => p.role == 'user' && p.isActive && !p.isDeleted)
                        .length ??
                    0;

                final monthReport = ExpenseReportData.build(
                  startDate: monthStart,
                  endDate: AppDateUtils.endOfMonth(now),
                  periodLabel: AppDateUtils.formatMonthYear(now),
                  transactions: monthExpenses,
                );

                final recent = expenses.take(6).toList();

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    GridView.count(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: 2,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 1.5,
                      children: [
                        StatCard(
                          label: 'Monthly Expenses',
                          value: currency.format(monthTotal),
                          icon: Icons.calendar_month_outlined,
                          color: const Color(0xFF2563EB),
                          subtitle: AppDateUtils.formatMonthYear(now),
                        ),
                        StatCard(
                          label: 'Yearly Expenses',
                          value: currency.format(yearTotal),
                          icon: Icons.bar_chart_outlined,
                          color: const Color(0xFF7C3AED),
                          subtitle: '${now.year}',
                        ),
                        StatCard(
                          label: 'Total Transactions',
                          value: '${expenses.length}',
                          icon: Icons.receipt_long_outlined,
                          color: const Color(0xFF0D9488),
                          subtitle: '${monthExpenses.length} this month',
                          onTap: () => onNavigateTab(2),
                        ),
                        StatCard(
                          label: 'Active Employees',
                          value: '$activeEmployees',
                          icon: Icons.people_outline,
                          color: const Color(0xFFD97706),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const UserManagementScreen(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    CategoryPieChartCard(
                      title: 'Category-wise Expenses (${AppDateUtils.formatMonthYear(now)})',
                      items: monthReport.categoryBreakdown,
                      currency: currency,
                    ),
                    const SizedBox(height: 12),
                    BreakdownBarListCard(
                      title: 'Payment Method Breakdown (This Month)',
                      items: monthReport.paymentMethodBreakdown,
                      currency: currency,
                      colorBuilder: AppConstants.colorForPaymentMethod,
                    ),
                    const SizedBox(height: 12),
                    BreakdownBarListCard(
                      title: 'Employee-wise Expenses (This Month)',
                      items: monthReport.employeeBreakdown,
                      currency: currency,
                    ),
                    const SizedBox(height: 16),
                    SectionHeader(
                      title: 'Recent Company Transactions',
                      actionLabel: 'View All',
                      onAction: () => onNavigateTab(2),
                    ),
                    const SizedBox(height: 8),
                    if (recent.isEmpty)
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'No company expenses yet.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    else
                      for (final e in recent) ...[
                        ExpenseCard(
                          expense: e,
                          currency: currency,
                          showEmployee: true,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ExpenseDetailScreen(
                                expense: e,
                                isAdminMode: true,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
