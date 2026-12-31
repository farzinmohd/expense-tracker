import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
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
              ? 'All schedules are up to date.'
              : 'Generated $count due expense(s).',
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
        title: const Text('Recurring'),
        actions: [
          IconButton(
            tooltip: 'Run Due Schedules',
            icon: _generating
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.play_arrow_rounded, size: 24),
            onPressed: _generating ? null : _generateDue,
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add_recurring_fab',
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const AddEditRecurringScreen()),
        ),
        icon: const Icon(Icons.add),
        label: const Text('New Schedule'),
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
              icon: Icons.autorenew_rounded,
              title: 'No recurring bills',
              message: 'Automate rent, internet, or regular subscriptions.',
              actionLabel: 'New Schedule',
              onAction: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AddEditRecurringScreen()),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
            children: [
              SurfaceGroup(
                children: [
                  for (final r in items)
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      title: Text(
                        r.title,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${r.frequencyLabel} · ${r.categoryName} · Next ${AppDateUtils.formatShort(r.nextDueDate)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                currency.format(r.amount),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: AppTheme.tabularFigures,
                                ),
                              ),
                              Text(
                                r.status.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: r.isActive
                                      ? AppColors.positive
                                      : (r.isPaused
                                          ? AppColors.warning
                                          : AppColors.lightMuted),
                                ),
                              ),
                            ],
                          ),
                          PopupMenuButton<String>(
                            icon: const Icon(Icons.more_horiz_rounded, size: 20),
                            onSelected: (v) async {
                              if (v == 'edit') {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => AddEditRecurringScreen(existing: r),
                                  ),
                                );
                              } else if (v == 'pause') {
                                _changeStatus(r, 'paused');
                              } else if (v == 'resume') {
                                _changeStatus(r, 'active');
                              } else if (v == 'stop') {
                                _changeStatus(r, 'stopped');
                              } else if (v == 'delete') {
                                final ok = await showConfirmDialog(
                                  context,
                                  title: 'Delete Schedule?',
                                  message:
                                      'Previously generated expenses stay in history.',
                                );
                                if (ok) {
                                  await ref
                                      .read(recurringExpenseServiceProvider)
                                      .delete(r.id);
                                  ref.read(dataRefreshProvider.notifier).bump();
                                }
                              }
                            },
                            itemBuilder: (_) => [
                              const PopupMenuItem(value: 'edit', child: Text('Edit')),
                              if (r.isActive)
                                const PopupMenuItem(value: 'pause', child: Text('Pause')),
                              if (r.isPaused)
                                const PopupMenuItem(value: 'resume', child: Text('Resume')),
                              if (!r.isStopped)
                                const PopupMenuItem(value: 'stop', child: Text('Stop')),
                              const PopupMenuItem(value: 'delete', child: Text('Delete')),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
