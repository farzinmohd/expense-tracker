import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/date_utils.dart';
import '../../core/widgets/charts.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/expense_card.dart';
import '../../models/report_models.dart';
import '../../providers/auth_provider.dart';
import '../../providers/data_providers.dart';
import '../../providers/settings_provider.dart';
import '../../services/supabase_service.dart';
import '../shared/add_edit_expense_screen.dart';
import '../shared/expense_detail_screen.dart';

class UserDashboardScreen extends ConsumerStatefulWidget {
  final VoidCallback onViewAllExpenses;
  final VoidCallback? onViewReports;

  const UserDashboardScreen({
    super.key,
    required this.onViewAllExpenses,
    this.onViewReports,
  });

  @override
  ConsumerState<UserDashboardScreen> createState() => _UserDashboardScreenState();
}

class _UserDashboardScreenState extends ConsumerState<UserDashboardScreen> {
  int _sectionTab = 0; // 0 = Recent, 1 = Breakdown

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(authControllerProvider).profile;
    final currency = ref.watch(currencyProvider);
    final now = DateTime.now();
    final expensesAsync = ref.watch(yearExpensesProvider(now.year));
    final theme = Theme.of(context);
    final firstName = profile?.fullName.split(' ').first ?? 'there';

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Hi, $firstName',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
              ),
            ),
            Text(
              AppDateUtils.formatMonthYear(now),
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
          const SizedBox(width: 4),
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
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                // Calm hero summary card
                HeroBalanceCard(
                  label: 'Spent this month',
                  value: currency.format(monthTotal),
                  badgeText: '${monthExpenses.length} txns',
                  metrics: [
                    (label: 'Today', value: currency.format(todayTotal)),
                    (label: 'This week', value: currency.format(weekTotal)),
                    (label: 'This year', value: currency.format(yearTotal)),
                  ],
                ),
                const SizedBox(height: 18),

                // Quick actions
                Row(
                  children: [
                    QuickActionButton(
                      icon: Icons.add_rounded,
                      label: 'Add Expense',
                      primary: true,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const AddEditExpenseScreen(),
                        ),
                      ),
                    ),
                    QuickActionButton(
                      icon: Icons.receipt_long_outlined,
                      label: 'History',
                      onTap: widget.onViewAllExpenses,
                    ),
                    QuickActionButton(
                      icon: Icons.bar_chart_rounded,
                      label: 'Reports',
                      onTap: () {
                        if (widget.onViewReports != null) {
                          widget.onViewReports!();
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 22),

                // Progressive disclosure: switch cleanly between Recent and Breakdown
                PillSegmentedBar(
                  labels: const ['Recent', 'Breakdown'],
                  selectedIndex: _sectionTab,
                  onChanged: (i) => setState(() => _sectionTab = i),
                ),
                const SizedBox(height: 16),

                if (_sectionTab == 0) ...[
                  SectionHeader(
                    title: 'Recent activity',
                    actionLabel: recent.isEmpty ? null : 'See all',
                    onAction: widget.onViewAllExpenses,
                  ),
                  const SizedBox(height: 10),
                  if (recent.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          children: [
                            Text(
                              'No expenses yet',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Tap "Add Expense" to log your first entry.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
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
                            embedded: true,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => ExpenseDetailScreen(expense: e),
                              ),
                            ),
                          ),
                      ],
                    ),
                ] else ...[
                  CategoryPieChartCard(
                    title: 'By category',
                    items: report.categoryBreakdown,
                    currency: currency,
                  ),
                  const SizedBox(height: 12),
                  BreakdownBarListCard(
                    title: 'By payment method',
                    items: report.paymentMethodBreakdown,
                    currency: currency,
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
