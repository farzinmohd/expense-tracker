import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/charts.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/expense_card.dart';
import '../../models/report_models.dart';
import '../../models/user_profile.dart';
import '../../providers/auth_provider.dart';
import '../../providers/data_providers.dart';
import '../../providers/settings_provider.dart';
import '../../services/supabase_service.dart';
import '../shared/expense_detail_screen.dart';
import 'add_edit_user_screen.dart';

class EmployeeDetailScreen extends ConsumerWidget {
  final UserProfile profile;

  const EmployeeDetailScreen({super.key, required this.profile});

  Future<void> _toggleActive(BuildContext context, WidgetRef ref) async {
    final svc = ref.read(userManagementServiceProvider);
    final actionLabel = profile.isActive ? 'Deactivate' : 'Reactivate';
    final confirmed = await showConfirmDialog(
      context,
      title: '$actionLabel Employee?',
      message: profile.isActive
          ? '${profile.fullName} will be signed out and blocked from logging in until reactivated. Historical expenses remain preserved.'
          : '${profile.fullName} will be allowed to sign in again.',
      confirmLabel: actionLabel,
      isDestructive: profile.isActive,
    );
    if (!confirmed) return;

    try {
      if (profile.isActive) {
        await svc.deactivateEmployee(profile.id);
      } else {
        await svc.reactivateEmployee(profile.id);
      }
      ref.read(dataRefreshProvider.notifier).bump();
      if (context.mounted) {
        showAppSnackBar(
          context,
          profile.isActive ? 'Employee deactivated.' : 'Employee reactivated.',
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (context.mounted) {
        showAppSnackBar(context, SupabaseService.friendlyError(e), isError: true);
      }
    }
  }

  Future<void> _softDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete Employee Account?',
      message:
          '${profile.fullName} will lose access permanently. All historical expenses and name attribution will be preserved for accounting accuracy.',
      confirmLabel: 'Delete Account',
    );
    if (!confirmed) return;

    try {
      await ref.read(userManagementServiceProvider).softDeleteEmployee(profile.id);
      ref.read(dataRefreshProvider.notifier).bump();
      if (context.mounted) {
        showAppSnackBar(context, 'Employee account removed (history preserved).');
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (context.mounted) {
        showAppSnackBar(context, SupabaseService.friendlyError(e), isError: true);
      }
    }
  }

  Future<void> _resetPassword(BuildContext context, WidgetRef ref) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset Temporary Password'),
        content: TextField(
          controller: ctrl,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'New Password (min 8 chars)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (ok == true && ctrl.text.length >= 8) {
      try {
        await ref.read(userManagementServiceProvider).resetEmployeePassword(
              userId: profile.id,
              newPassword: ctrl.text,
            );
        if (context.mounted) {
          showAppSnackBar(context, 'Password reset successfully.');
        }
      } catch (e) {
        if (context.mounted) {
          showAppSnackBar(context, SupabaseService.friendlyError(e), isError: true);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final myId = ref.watch(authControllerProvider).profile?.id;
    final isSelf = myId == profile.id;
    final currency = ref.watch(currencyProvider);
    final allExpAsync = ref.watch(allExpensesProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Employee Details'),
        actions: [
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () async {
              final updated = await Navigator.of(context).push<bool>(
                MaterialPageRoute(
                  builder: (_) => AddEditUserScreen(existing: profile),
                ),
              );
              if (updated == true && context.mounted) {
                Navigator.of(context).pop();
              }
            },
          ),
        ],
      ),
      body: allExpAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => ErrorStateView(
          message: SupabaseService.friendlyError(err),
          onRetry: () => ref.read(dataRefreshProvider.notifier).bump(),
        ),
        data: (allExpenses) {
          final empExp =
              allExpenses.where((e) => e.createdBy == profile.id).toList();
          final now = DateTime.now();
          final today = AppDateUtils.dateOnly(now);
          final weekStart = AppDateUtils.startOfWeek(now);
          final monthStart = AppDateUtils.startOfMonth(now);
          final yearStart = AppDateUtils.startOfYear(now);

          double sumSince(DateTime d) => empExp
              .where((e) => !e.expenseDate.isBefore(d))
              .fold<double>(0, (s, e) => s + e.amount);

          final report = ExpenseReportData.build(
            startDate: yearStart,
            endDate: now,
            periodLabel: '${now.year}',
            transactions: empExp,
          );

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: profile.isActive
                            ? theme.colorScheme.primary
                            : Colors.grey,
                        child: Text(
                          profile.initials,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              profile.fullName,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(profile.email, style: theme.textTheme.bodySmall),
                            if (profile.phone != null && profile.phone!.isNotEmpty)
                              Text(profile.phone!, style: theme.textTheme.bodySmall),
                            const SizedBox(height: 6),
                            Text(
                              profile.isActive ? 'Status: Active' : 'Status: Deactivated',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: profile.isActive ? Colors.green.shade700 : Colors.red,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (!isSelf) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _toggleActive(context, ref),
                      icon: Icon(
                        profile.isActive ? Icons.block_outlined : Icons.check_circle_outline,
                        size: 18,
                      ),
                      label: Text(profile.isActive ? 'Deactivate' : 'Reactivate'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _resetPassword(context, ref),
                      icon: const Icon(Icons.lock_reset_outlined, size: 18),
                      label: const Text('Reset Password'),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: theme.colorScheme.error,
                      ),
                      onPressed: () => _softDelete(context, ref),
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: const Text('Remove'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 1.5,
                children: [
                  StatCard(
                    label: 'Today',
                    value: currency.format(sumSince(today)),
                    icon: Icons.today_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  StatCard(
                    label: 'This Week',
                    value: currency.format(sumSince(weekStart)),
                    icon: Icons.date_range_outlined,
                    color: const Color(0xFF0D9488),
                  ),
                  StatCard(
                    label: 'This Month',
                    value: currency.format(sumSince(monthStart)),
                    icon: Icons.calendar_month_outlined,
                    color: const Color(0xFF2563EB),
                  ),
                  StatCard(
                    label: 'This Year',
                    value: currency.format(sumSince(yearStart)),
                    icon: Icons.trending_up_outlined,
                    color: const Color(0xFFD97706),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              BreakdownBarListCard(
                title: 'Category Breakdown',
                items: report.categoryBreakdown,
                currency: currency,
              ),
              const SizedBox(height: 12),
              BreakdownBarListCard(
                title: 'Payment Method Breakdown',
                items: report.paymentMethodBreakdown,
                currency: currency,
                colorBuilder: AppConstants.colorForPaymentMethod,
              ),
              const SizedBox(height: 16),
              Text(
                'Transaction History (${empExp.length})',
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              if (empExp.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Text('No expenses recorded by this employee.'),
                  ),
                )
              else
                for (final e in empExp) ...[
                  ExpenseCard(
                    expense: e,
                    currency: currency,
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
    );
  }
}
