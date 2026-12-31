import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/expense_card.dart';
import '../../models/category_model.dart';
import '../../models/expense_model.dart';
import '../../providers/data_providers.dart';
import '../../providers/settings_provider.dart';
import '../../services/supabase_service.dart';
import '../shared/add_edit_expense_screen.dart';
import '../shared/expense_detail_screen.dart';

class MyExpensesScreen extends ConsumerStatefulWidget {
  const MyExpensesScreen({super.key});

  @override
  ConsumerState<MyExpensesScreen> createState() => _MyExpensesScreenState();
}

class _MyExpensesScreenState extends ConsumerState<MyExpensesScreen> {
  final _searchCtrl = TextEditingController();
  ExpenseFilter _filter = const ExpenseFilter();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openFilters(List<CategoryModel> categories) async {
    String? catId = _filter.categoryId;
    String? pm = _filter.paymentMethod;
    DateTime? start = _filter.startDate;
    DateTime? end = _filter.endDate;
    ExpenseSort sort = _filter.sort;
    final minCtrl = TextEditingController(
      text: _filter.minAmount?.toStringAsFixed(0) ?? '',
    );
    final maxCtrl = TextEditingController(
      text: _filter.maxAmount?.toStringAsFixed(0) ?? '',
    );

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Filter & Sort',
                      style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    TextButton(
                      onPressed: () {
                        setState(() => _filter = ExpenseFilter(query: _searchCtrl.text));
                        Navigator.of(ctx).pop();
                      },
                      child: const Text('Reset'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<ExpenseSort>(
                  initialValue: sort,
                  decoration: const InputDecoration(labelText: 'Sort By'),
                  items: ExpenseSort.values
                      .map((s) => DropdownMenuItem(value: s, child: Text(s.label)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setSheetState(() => sort = v);
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  initialValue: catId,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('All Categories')),
                    ...categories.map(
                      (c) => DropdownMenuItem(value: c.id, child: Text(c.name)),
                    ),
                  ],
                  onChanged: (v) => setSheetState(() => catId = v),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  initialValue: pm,
                  decoration: const InputDecoration(labelText: 'Payment Method'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('All Methods')),
                    ...AppConstants.paymentMethods.map(
                      (m) => DropdownMenuItem(value: m, child: Text(m)),
                    ),
                  ],
                  onChanged: (v) => setSheetState(() => pm = v),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final p = await showDatePicker(
                            context: ctx,
                            initialDate: start ?? DateTime.now(),
                            firstDate: DateTime(2020),
                            lastDate: DateTime.now().add(const Duration(days: 30)),
                          );
                          if (p != null) setSheetState(() => start = p);
                        },
                        child: Text(
                          start == null ? 'From date' : AppDateUtils.formatMedium(start!),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final p = await showDatePicker(
                            context: ctx,
                            initialDate: end ?? DateTime.now(),
                            firstDate: DateTime(2020),
                            lastDate: DateTime.now().add(const Duration(days: 30)),
                          );
                          if (p != null) setSheetState(() => end = p);
                        },
                        child: Text(
                          end == null ? 'To date' : AppDateUtils.formatMedium(end!),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: minCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Min Amount'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: maxCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Max Amount'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () {
                    setState(() {
                      _filter = ExpenseFilter(
                        query: _searchCtrl.text,
                        categoryId: catId,
                        paymentMethod: pm,
                        startDate: start,
                        endDate: end,
                        minAmount: double.tryParse(minCtrl.text.trim()),
                        maxAmount: double.tryParse(maxCtrl.text.trim()),
                        sort: sort,
                      );
                    });
                    Navigator.of(ctx).pop();
                  },
                  child: const Text('Apply'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final expensesAsync = ref.watch(allExpensesProvider);
    final categories = ref.watch(activeCategoriesProvider).value ?? [];
    final currency = ref.watch(currencyProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Expenses'),
        actions: [
          IconButton(
            tooltip: 'Filter',
            icon: Badge(
              isLabelVisible: _filter.activeFilterCount > 0,
              label: Text('${_filter.activeFilterCount}'),
              child: const Icon(Icons.tune_rounded, size: 22),
            ),
            onPressed: () => _openFilters(categories),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Search expenses...',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _filter = _filter.copyWith(query: ''));
                        },
                      )
                    : null,
              ),
              onChanged: (val) => setState(() => _filter = _filter.copyWith(query: val)),
            ),
          ),
          Expanded(
            child: expensesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => ErrorStateView(
                message: SupabaseService.friendlyError(err),
                onRetry: () => ref.read(dataRefreshProvider.notifier).bump(),
              ),
              data: (all) {
                final filtered = _filter.apply(all);
                final total = filtered.fold<double>(0, (s, e) => s + e.amount);

                if (filtered.isEmpty) {
                  return EmptyStateView(
                    icon: Icons.receipt_long_outlined,
                    title: all.isEmpty ? 'No expenses yet' : 'No matching results',
                    message: all.isEmpty
                        ? 'Your recorded expenses will show up here.'
                        : 'Try clearing your search or filters.',
                    actionLabel: all.isEmpty ? 'Add Expense' : null,
                    onAction: all.isEmpty
                        ? () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const AddEditExpenseScreen(),
                              ),
                            )
                        : null,
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async => ref.read(dataRefreshProvider.notifier).bump(),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 96),
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${filtered.length} transactions',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Text(
                              currency.format(total),
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                fontFeatures: AppTheme.tabularFigures,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SurfaceGroup(
                        children: [
                          for (final e in filtered)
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
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
