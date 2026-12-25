import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/date_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/recurring_expense_model.dart';
import '../../providers/data_providers.dart';
import '../../providers/settings_provider.dart';
import '../../services/supabase_service.dart';
import 'add_edit_recurring_screen.dart';

class RecurringExpensesScreen extends ConsumerStatefulWidget {
  const RecurringExpensesScreen({super.key});

  @override
  ConsumerState<RecurringExpensesScreen> createState() =>
      _RecurringExpensesScreenState();
}

class _RecurringExpensesScreenState extends ConsumerState<RecurringExpensesScreen> {
  bool _generating = false;

  Future<void> _generateDue() async {
    setState(() => _generating = true);
    try {
      final count =
          await ref.read(recurringExpenseServiceProvider).generateDueExpenses();
      ref.read(dataRefreshProvider.notifier).bump();
      if (mounted) {
        showAppSnackBar(
          context,
          count == 0
              ? 'All recurring expenses are up to date (no duplicates created).'
              : 'Generated $count due recurring expense(s).',
        );
      }
    } catch (e) {
      if (mounted) showAppSnackBar(context, SupabaseService.friendlyError(e), isError: true);
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  Future<void> _changeStatus(RecurringExpenseModel rec, String status) async {
    try {
      await ref.read(recurringExpenseServiceProvider).setStatus(rec.id, status);
      ref.read(dataRefreshProvider.notifier).bump();
      if (mounted) showAppSnackBar(context, 'Schedule marked as $status.');
    } catch (e) {
      if (mounted) showAppSnackBar(context, SupabaseService.friendlyError(e), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final recurringAsync = ref.watch(recurringExpensesProvider);
    final currency = ref.watch(currencyProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Recurring Expenses'),
        actions: [
          IconButton(
            tooltip: 'Generate Due Expenses Now',
            icon: _generating
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.play_arrow_outlined),
            onPressed: _generating ? null : _generateDue,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add_recurring_fab',
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const AddEditRecurringScreen()),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Add Schedule'),
      ),
      body: recurringAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => ErrorStateView(
          message: SupabaseService.friendlyError(err),
          onRetry: () => ref.read(dataRefreshProvider.notifier).bump(),
        ),
        data: (items) {
          if (items.isEmpty) {
            return EmptyStateView(
              icon: Icons.autorenew_outlined,
              title: 'No recurring schedules',
              message:
                  'Set up automated bills like rent, internet, or maintenance. Duplicates are automatically prevented.',
              actionLabel: 'Add Schedule',
              onAction: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AddEditRecurringScreen()),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            itemCount: items.length,
            itemBuilder: (ctx, i) {
              final r = items[i];
              final statusColor = r.isActive
                  ? const Color(0xFF15803D)
                  : (r.isPaused ? const Color(0xFFB45309) : Colors.grey);

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                r.title,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: statusColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                r.status.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: statusColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${currency.format(r.amount)} • ${r.frequencyLabel} • ${r.categoryName} • ${r.paymentMethod}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Next due: ${AppDateUtils.formatMedium(r.nextDueDate)}${r.endDate != null ? ' • Ends: ${AppDateUtils.formatMedium(r.endDate!)}' : ''}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => AddEditRecurringScreen(existing: r),
                                ),
                              ),
                              icon: const Icon(Icons.edit_outlined, size: 16),
                              label: const Text('Edit'),
                            ),
                            if (r.isActive)
                              OutlinedButton.icon(
                                onPressed: () => _changeStatus(r, 'paused'),
                                icon: const Icon(Icons.pause_outlined, size: 16),
                                label: const Text('Pause'),
                              ),
                            if (r.isPaused)
                              OutlinedButton.icon(
                                onPressed: () => _changeStatus(r, 'active'),
                                icon: const Icon(Icons.play_arrow_outlined, size: 16),
                                label: const Text('Resume'),
                              ),
                            if (!r.isStopped)
                              OutlinedButton.icon(
                                onPressed: () => _changeStatus(r, 'stopped'),
                                icon: const Icon(Icons.stop_outlined, size: 16),
                                label: const Text('Stop'),
                              ),
                            IconButton(
                              tooltip: 'Delete Schedule',
                              icon: Icon(Icons.delete_outline,
                                  color: theme.colorScheme.error),
                              onPressed: () async {
                                final ok = await showConfirmDialog(
                                  context,
                                  title: 'Delete Schedule?',
                                  message:
                                      'Already generated expense records will be kept in history.',
                                );
                                if (ok) {
                                  await ref
                                      .read(recurringExpenseServiceProvider)
                                      .delete(r.id);
                                  ref.read(dataRefreshProvider.notifier).bump();
                                }
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
