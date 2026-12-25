import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/charts.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/expense_card.dart';
import '../../models/report_models.dart';
import '../../providers/auth_provider.dart';
import '../../providers/data_providers.dart';
import '../../providers/settings_provider.dart';
import '../../services/supabase_service.dart';
import '../shared/expense_detail_screen.dart';

class UserDashboardScreen extends ConsumerWidget {
  final VoidCallback onViewAllExpenses;

  const UserDashboardScreen({super.key, required this.onViewAllExpenses});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(authControllerProvider).profile;
    final currency = ref.watch(currencyProvider);
    final now = DateTime.now();
    final expensesAsync = ref.watch(yearExpensesProvider(now.year));
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Welcome, ${profile?.fullName.split(' ').first ?? 'Employee'}',
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            Text(
              'Personal Expense Overview',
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
        ],
      ),
      body: expensesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => ErrorStateView(
          message: SupabaseService.friendlyError(err),
          onRetry: () => ref.read(dataRefreshProvider.notifier).bump(),
        ),
        data: (expenses) {
          final today = AppDateUtils.dateOnly(now);
          final weekStart = AppDateUtils.startOfWeek(now);
          final monthStart = AppDateUtils.startOfMonth(now);

          double todayTotal = 0;
          double weekTotal = 0;
          double monthTotal = 0;
          double yearTotal = 0;

          for (final e in expenses) {
            yearTotal += e.amount;
            if (!e.expenseDate.isBefore(monthStart)) monthTotal += e.amount;
            if (!e.expenseDate.isBefore(weekStart)) weekTotal += e.amount;
            if (AppDateUtils.isSameDay(e.expenseDate, today)) todayTotal += e.amount;
          }

          final monthExpenses =
              expenses.where((e) => !e.expenseDate.isBefore(monthStart)).toList();
          final report = ExpenseReportData.build(
            startDate: monthStart,
            endDate: AppDateUtils.endOfMonth(now),
            periodLabel: AppDateUtils.formatMonthYear(now),
            transactions: monthExpenses,
          );

          final recent = expenses.take(6).toList();

          return RefreshIndicator(
            onRefresh: () async => ref.read(dataRefreshProvider.notifier).bump(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              children: [
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 1.48,
                  children: [
                    StatCard(
                      label: 'Today',
                      value: currency.format(todayTotal),
                      icon: Icons.today_outlined,
                      color: theme.colorScheme.primary,
                    ),
                    StatCard(
                      label: 'This Week',
                      value: currency.format(weekTotal),
                      icon: Icons.date_range_outlined,
                      color: const Color(0xFF0D9488),
                    ),
                    StatCard(
                      label: 'This Month',
                      value: currency.format(monthTotal),
                      icon: Icons.calendar_month_outlined,
                      color: const Color(0xFF2563EB),
                      subtitle: '${monthExpenses.length} txns',
                    ),
                    StatCard(
                      label: 'This Year',
                      value: currency.format(yearTotal),
                      icon: Icons.trending_up_outlined,
                      color: const Color(0xFFD97706),
                      subtitle: '${expenses.length} txns',
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                CategoryPieChartCard(
                  title: 'Category Breakdown (${AppDateUtils.formatMonthYear(now)})',
                  items: report.categoryBreakdown,
                  currency: currency,
                ),
                const SizedBox(height: 12),
                BreakdownBarListCard(
                  title: 'Payment Method Summary (This Month)',
                  items: report.paymentMethodBreakdown,
                  currency: currency,
                  colorBuilder: AppConstants.colorForPaymentMethod,
                ),
                const SizedBox(height: 16),
                SectionHeader(
                  title: 'Recent Transactions',
                  actionLabel: 'View All',
                  onAction: onViewAllExpenses,
                ),
                const SizedBox(height: 8),
                if (recent.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'No expenses recorded yet. Tap "Add Expense" to get started.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                else
                  for (final e in recent) ...[
                    ExpenseCard(
                      expense: e,
                      currency: currency,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ExpenseDetailScreen(expense: e),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
              ],
            ),
          );
        },
      ),
    );
  }
}
