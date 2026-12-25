import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/expense_card.dart';
import '../../models/category_model.dart';
import '../../models/expense_model.dart';
import '../../models/user_profile.dart';
import '../../providers/data_providers.dart';
import '../../providers/settings_provider.dart';
import '../../services/supabase_service.dart';
import '../shared/add_edit_expense_screen.dart';
import '../shared/expense_detail_screen.dart';

class AllExpensesScreen extends ConsumerStatefulWidget {
  const AllExpensesScreen({super.key});

  @override
  ConsumerState<AllExpensesScreen> createState() => _AllExpensesScreenState();
}

class _AllExpensesScreenState extends ConsumerState<AllExpensesScreen> {
  final _searchCtrl = TextEditingController();
  ExpenseFilter _filter = const ExpenseFilter();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openFilters(
    List<CategoryModel> categories,
    List<UserProfile> profiles,
  ) async {
    String? catId = _filter.categoryId;
    String? empId = _filter.employeeId;
    String? pm = _filter.paymentMethod;
    DateTime? start = _filter.startDate;
    DateTime? end = _filter.endDate;
    ExpenseSort sort = _filter.sort;
    final minCtrl = TextEditingController(text: _filter.minAmount?.toStringAsFixed(0) ?? '');
    final maxCtrl = TextEditingController(text: _filter.maxAmount?.toStringAsFixed(0) ?? '');

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            0,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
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
                      'Filter & Sort Company Expenses',
                      style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    TextButton(
                      onPressed: () {
                        setState(() => _filter = ExpenseFilter(query: _searchCtrl.text));
                        Navigator.of(ctx).pop();
                      },
                      child: const Text('Clear'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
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
                  initialValue: empId,
                  decoration: const InputDecoration(labelText: 'Employee'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('All Employees')),
                    ...profiles.map(
                      (p) => DropdownMenuItem(value: p.id, child: Text(p.fullName)),
                    ),
                  ],
                  onChanged: (v) => setSheetState(() => empId = v),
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
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.date_range, size: 18),
                        label: Text(start == null ? 'From' : AppDateUtils.formatMedium(start!)),
                        onPressed: () async {
                          final p = await showDatePicker(
                            context: ctx,
                            initialDate: start ?? DateTime.now(),
                            firstDate: DateTime(2020),
                            lastDate: DateTime.now().add(const Duration(days: 30)),
                          );
                          if (p != null) setSheetState(() => start = p);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.date_range, size: 18),
                        label: Text(end == null ? 'To' : AppDateUtils.formatMedium(end!)),
                        onPressed: () async {
                          final p = await showDatePicker(
                            context: ctx,
                            initialDate: end ?? DateTime.now(),
                            firstDate: DateTime(2020),
                            lastDate: DateTime.now().add(const Duration(days: 30)),
                          );
                          if (p != null) setSheetState(() => end = p);
                        },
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
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: maxCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Max Amount'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: () {
                    setState(() {
                      _filter = ExpenseFilter(
                        query: _searchCtrl.text,
                        employeeId: empId,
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
                  child: const Text('Apply Filters'),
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
    final categories = ref.watch(allCategoriesProvider).value ?? [];
    final profiles = ref.watch(allProfilesProvider).value ?? [];
    final currency = ref.watch(currencyProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('All Company Expenses'),
        actions: [
          IconButton(
            tooltip: 'Filter & Sort',
            icon: Badge(
              isLabelVisible: _filter.activeFilterCount > 0,
              label: Text('${_filter.activeFilterCount}'),
              child: const Icon(Icons.filter_list),
            ),
            onPressed: () => _openFilters(categories, profiles),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'all_expenses_fab',
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => const AddEditExpenseScreen(isAdminMode: true),
          ),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Add Expense'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Search employee, title, or description...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _filter = _filter.copyWith(query: ''));
                        },
                      )
                    : null,
              ),
              onChanged: (v) => setState(() => _filter = _filter.copyWith(query: v)),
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
                final cashTotal = filtered
                    .where((e) => e.isCash)
                    .fold<double>(0, (s, e) => s + e.amount);

                if (filtered.isEmpty) {
                  return const EmptyStateView(
                    icon: Icons.receipt_long_outlined,
                    title: 'No matching expenses',
                    message: 'Try adjusting your search or filter criteria.',
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async => ref.read(dataRefreshProvider.notifier).bump(),
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                    itemCount: filtered.length + 1,
                    itemBuilder: (ctx, i) {
                      if (i == 0) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${filtered.length} txns (Cash: ${currency.format(cashTotal)})',
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                              Text(
                                'Total: ${currency.format(total)}',
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                      fontWeight: FontWeight.w800,
                                    ),
                              ),
                            ],
                          ),
                        );
                      }
                      final e = filtered[i - 1];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: ExpenseCard(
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
                      );
                    },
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
