import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/date_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../providers/data_providers.dart';
import '../../providers/settings_provider.dart';
import '../../services/supabase_service.dart';
import 'daily_cash_book_screen.dart';

class CashBookHistoryScreen extends ConsumerStatefulWidget {
  const CashBookHistoryScreen({super.key});

  @override
  ConsumerState<CashBookHistoryScreen> createState() => _CashBookHistoryScreenState();
}

class _CashBookHistoryScreenState extends ConsumerState<CashBookHistoryScreen> {
  late DateTime _start;
  late DateTime _end;

  @override
  void initState() {
    super.initState();
    final now = AppDateUtils.dateOnly(DateTime.now());
    _end = now;
    _start = now.subtract(const Duration(days: 60));
  }

  Future<void> _pickRange() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 30)),
      initialDateRange: DateTimeRange(start: _start, end: _end),
    );
    if (range != null) {
      setState(() {
        _start = range.start;
        _end = range.end;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final rangeKey = (
      start: AppDateUtils.toIsoDate(_start),
      end: AppDateUtils.toIsoDate(_end),
    );
    final historyAsync = ref.watch(cashBookHistoryProvider(rangeKey));
    final currency = ref.watch(currencyProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cash Book History'),
        actions: [
          IconButton(
            tooltip: 'Select Date Range',
            icon: const Icon(Icons.date_range_outlined),
            onPressed: _pickRange,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: InkWell(
              onTap: _pickRange,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      const Icon(Icons.date_range, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          AppDateUtils.formatRange(_start, _end),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      const Text('Change', style: TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: historyAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => ErrorStateView(
                message: SupabaseService.friendlyError(err),
                onRetry: () => ref.read(dataRefreshProvider.notifier).bump(),
              ),
              data: (items) {
                if (items.isEmpty) {
                  return const EmptyStateView(
                    icon: Icons.menu_book_outlined,
                    title: 'No statements in range',
                    message: 'Daily statements appear automatically when income or expenses are recorded.',
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: items.length,
                  itemBuilder: (ctx, i) {
                    final item = items[i];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Card(
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          title: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                AppDateUtils.formatMedium(item.date),
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              Text(
                                'Closing: ${currency.format(item.closingCashBalance)}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: theme.colorScheme.primary,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              'Opening: ${currency.format(item.openingBalance)} • In: ${currency.format(item.totalReceipts)} • Exp: ${currency.format(item.totalExpenses)} (${item.transactionCount})',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  DailyCashBookScreen(initialDate: item.date),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
