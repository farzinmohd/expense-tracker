import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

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
import 'add_cash_book_entry_screen.dart';
import 'admin_settings_screen.dart';
import 'categories_screen.dart';
import 'user_management_screen.dart';

class AdminDashboardScreen extends ConsumerStatefulWidget {
  final ValueChanged<int> onNavigateTab;

  const AdminDashboardScreen({super.key, required this.onNavigateTab});

  @override
  ConsumerState<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen> {
  int _tab = 0; // 0 = Overview, 1 = Analytics

  @override
  Widget build(BuildContext context) {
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
              company?.companyName ?? 'Expensey',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
              ),
            ),
            Text(
              AppDateUtils.formatMedium(now),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded, size: 22),
            onPressed: () => ref.read(dataRefreshProvider.notifier).bump(),
          ),
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined, size: 21),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AdminSettingsScreen()),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.read(dataRefreshProvider.notifier).bump(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            // Hero Today's Cash Position Card
            cashBookAsync.when(
              loading: () => const Card(
                child: Padding(
                  padding: EdgeInsets.all(42),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ),
              error: (err, _) => ErrorStateView(
                message: SupabaseService.friendlyError(err),
                onRetry: () => ref.read(dataRefreshProvider.notifier).bump(),
              ),
              data: (cb) => HeroBalanceCard(
                label: 'Closing cash balance',
                value: currency.format(cb.closingCashBalance),
                badgeText: 'Cash Book',
                onTap: () => widget.onNavigateTab(1),
                metrics: [
                  (label: 'Opening', value: currency.format(cb.openingBalance)),
                  (label: 'Income', value: currency.format(cb.totalReceipts)),
                  (label: 'Expenses', value: currency.format(cb.totalExpenses)),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Calm 4-button quick actions row
            Row(
              children: [
                QuickActionButton(
                  icon: Icons.add_rounded,
                  label: 'Expense',
                  primary: true,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const AddEditExpenseScreen(isAdminMode: true),
                    ),
                  ),
                ),
                QuickActionButton(
                  icon: Icons.south_west_rounded,
                  label: 'Income',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => AddCashBookEntryScreen(initialDate: now),
                    ),
                  ),
                ),
                QuickActionButton(
                  icon: Icons.people_outline,
                  label: 'Users',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const UserManagementScreen()),
                  ),
                ),
                QuickActionButton(
                  icon: Icons.category_outlined,
                  label: 'Categories',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const CategoriesScreen()),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),

            PillSegmentedBar(
              labels: const ['Overview', 'Analytics'],
              selectedIndex: _tab,
              onChanged: (i) => setState(() => _tab = i),
            ),
            const SizedBox(height: 16),

            yearExpensesAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(32),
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

                if (_tab == 1) {
                  final monthReport = ExpenseReportData.build(
                    startDate: monthStart,
                    endDate: AppDateUtils.endOfMonth(now),
                    periodLabel: AppDateUtils.formatMonthYear(now),
                    transactions: monthExpenses,
                  );
                  return Column(
                    children: [
                      CategoryPieChartCard(
                        title: 'Categories (${AppDateUtils.formatMonthYear(now)})',
                        items: monthReport.categoryBreakdown,
                        currency: currency,
                      ),
                      const SizedBox(height: 12),
                      BreakdownBarListCard(
                        title: 'Payment methods',
                        items: monthReport.paymentMethodBreakdown,
                        currency: currency,
                      ),
                      const SizedBox(height: 12),
                      BreakdownBarListCard(
                        title: 'By employee',
                        items: monthReport.employeeBreakdown,
                        currency: currency,
                      ),
                    ],
                  );
                }

                final recent = expenses.take(5).toList();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    GridView.count(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 1.55,
                      children: [
                        StatCard(
                          label: 'This month',
                          value: currency.format(monthTotal),
                          icon: Icons.calendar_today_outlined,
                          color: theme.colorScheme.primary,
                          subtitle: '${monthExpenses.length} txns',
                        ),
                        StatCard(
                          label: 'This year',
                          value: currency.format(yearTotal),
                          icon: Icons.trending_up_rounded,
                          color: theme.colorScheme.primary,
                          subtitle: '${now.year}',
                        ),
                        StatCard(
                          label: 'Transactions',
                          value: '${expenses.length}',
                          icon: Icons.receipt_long_outlined,
                          color: theme.colorScheme.primary,
                          onTap: () => widget.onNavigateTab(2),
                        ),
                        StatCard(
                          label: 'Active staff',
                          value: '$activeEmployees',
                          icon: Icons.people_outline,
                          color: theme.colorScheme.primary,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const UserManagementScreen(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    SectionHeader(
                      title: 'Recent activity',
                      actionLabel: recent.isEmpty ? null : 'See all',
                      onAction: () => widget.onNavigateTab(2),
                    ),
                    const SizedBox(height: 10),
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
                      SurfaceGroup(
                        children: [
                          for (final e in recent)
                            ExpenseCard(
                              expense: e,
                              currency: currency,
                              showEmployee: true,
                              embedded: true,
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => ExpenseDetailScreen(
                                    expense: e,
                                    isAdminMode: true,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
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
