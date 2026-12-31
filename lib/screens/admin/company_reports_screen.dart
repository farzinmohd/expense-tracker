import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/charts.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/category_model.dart';
import '../../models/report_models.dart';
import '../../models/user_profile.dart';
import '../../providers/data_providers.dart';
import '../../providers/settings_provider.dart';
import '../../services/export_service.dart';
import '../../services/supabase_service.dart';
import '../shared/export_report_sheet.dart';

class CompanyReportsScreen extends ConsumerStatefulWidget {
  const CompanyReportsScreen({super.key});

  @override
  ConsumerState<CompanyReportsScreen> createState() => _CompanyReportsScreenState();
}

class _CompanyReportsScreenState extends ConsumerState<CompanyReportsScreen> {
  ReportPeriod _period = ReportPeriod.monthly;
  DateTime _anchor = AppDateUtils.dateOnly(DateTime.now());
  DateTime? _customStart;
  DateTime? _customEnd;
  String? _employeeId;
  String? _categoryId;
  String? _paymentMethod;
  int _tab = 0; // 0 = Summary, 1 = Breakdowns, 2 = Table
  bool _exporting = false;

  int get _activeFilters =>
      (_employeeId != null ? 1 : 0) +
      (_categoryId != null ? 1 : 0) +
      (_paymentMethod != null ? 1 : 0);

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: now.add(const Duration(days: 30)),
      initialDateRange: DateTimeRange(
        start: _customStart ?? AppDateUtils.startOfMonth(now),
        end: _customEnd ?? now,
      ),
    );
    if (range != null) {
      setState(() {
        _period = ReportPeriod.custom;
        _customStart = range.start;
        _customEnd = range.end;
      });
    }
  }

  Future<void> _openFilterSheet(
    List<UserProfile> profiles,
    List<CategoryModel> categories,
  ) async {
    String? emp = _employeeId;
    String? cat = _categoryId;
    String? pm = _paymentMethod;

    await showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Filter Report',
                      style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _employeeId = null;
                          _categoryId = null;
                          _paymentMethod = null;
                        });
                        Navigator.of(ctx).pop();
                      },
                      child: const Text('Reset'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  initialValue: emp,
                  decoration: const InputDecoration(labelText: 'Employee'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('All Employees')),
                    ...profiles.map(
                      (p) => DropdownMenuItem(value: p.id, child: Text(p.fullName)),
                    ),
                  ],
                  onChanged: (v) => setSheet(() => emp = v),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  initialValue: cat,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('All Categories')),
                    ...categories.map(
                      (c) => DropdownMenuItem(value: c.id, child: Text(c.name)),
                    ),
                  ],
                  onChanged: (v) => setSheet(() => cat = v),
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
                  onChanged: (v) => setSheet(() => pm = v),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () {
                    setState(() {
                      _employeeId = emp;
                      _categoryId = cat;
                      _paymentMethod = pm;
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

  Future<void> _export(
    DateTime start,
    DateTime end,
    String periodLabel,
    ExpenseReportData report,
    ExportFormat format,
  ) async {
    setState(() => _exporting = true);
    try {
      final company = await ref.read(companySettingsProvider.future);
      final currency = ref.read(currencyProvider);
      final entries = await ref
          .read(cashBookServiceProvider)
          .fetchEntriesForRange(startDate: start, endDate: end);

      final enriched = ExpenseReportData.build(
        startDate: start,
        endDate: end,
        periodLabel: periodLabel,
        transactions: report.transactions,
        cashBookEntries: entries,
      );

      final file = switch (format) {
        ExportFormat.pdf => await ExportService.generateExpenseReportPdf(
            report: enriched,
            company: company,
            currency: currency,
            reportTitle: 'Company Financial Report',
            isAdmin: true,
          ),
        ExportFormat.csv => await ExportService.generateExpenseReportCsv(
            report: enriched,
            currency: currency,
            filenamePrefix: 'Expensey_CompanyReport',
            includeEmployee: true,
          ),
        ExportFormat.excel => await ExportService.generateExpenseReportExcel(
            report: enriched,
            company: company,
            currency: currency,
            filenamePrefix: 'Expensey_CompanyReport',
            isAdmin: true,
          ),
      };

      await ExportService.shareFile(
        file,
        subject: 'Company Financial Report ($periodLabel)',
      );
    } catch (e) {
      if (mounted) showAppSnackBar(context, SupabaseService.friendlyError(e), isError: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final allExpAsync = ref.watch(allExpensesProvider);
    final profiles = ref.watch(allProfilesProvider).value ?? [];
    final categories = ref.watch(allCategoriesProvider).value ?? [];
    final currency = ref.watch(currencyProvider);
    final theme = Theme.of(context);

    final range = _period.rangeFor(
      _anchor,
      customStart: _customStart,
      customEnd: _customEnd,
    );
    final label = AppDateUtils.formatRange(range.start, range.end);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports'),
        actions: [
          IconButton(
            tooltip: 'Filter',
            icon: Badge(
              isLabelVisible: _activeFilters > 0,
              label: Text('$_activeFilters'),
              child: const Icon(Icons.tune_rounded, size: 22),
            ),
            onPressed: () => _openFilterSheet(profiles, categories),
          ),
          if (_exporting)
            const Padding(
              padding: EdgeInsets.all(14),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            IconButton(
              tooltip: 'Export',
              icon: const Icon(Icons.ios_share_rounded, size: 21),
              onPressed: () {
                final all = allExpAsync.value;
                if (all == null) return;
                final tx = all.where((e) {
                  if (e.expenseDate.isBefore(range.start) ||
                      e.expenseDate.isAfter(range.end)) {
                    return false;
                  }
                  if (_employeeId != null && e.createdBy != _employeeId) return false;
                  if (_categoryId != null && e.categoryId != _categoryId) return false;
                  if (_paymentMethod != null && e.paymentMethod != _paymentMethod) {
                    return false;
                  }
                  return true;
                }).toList();
                final report = ExpenseReportData.build(
                  startDate: range.start,
                  endDate: range.end,
                  periodLabel: label,
                  transactions: tx,
                );
                showExportFormatSheet(
                  context,
                  title: 'Export Company Report',
                  onSelected: (f) => _export(range.start, range.end, label, report, f),
                );
              },
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Row(
              children: [
                for (final p in ReportPeriod.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(p.label),
                      selected: _period == p,
                      showCheckmark: false,
                      labelStyle: TextStyle(
                        color: _period == p ? Colors.white : theme.colorScheme.onSurface,
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                      ),
                      onSelected: (_) {
                        if (p == ReportPeriod.custom) {
                          _pickCustomRange();
                        } else {
                          setState(() => _period = p);
                        }
                      },
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: allExpAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => ErrorStateView(
                message: SupabaseService.friendlyError(err),
                onRetry: () => ref.read(dataRefreshProvider.notifier).bump(),
              ),
              data: (all) {
                final filtered = all.where((e) {
                  if (e.expenseDate.isBefore(range.start) ||
                      e.expenseDate.isAfter(range.end)) {
                    return false;
                  }
                  if (_employeeId != null && e.createdBy != _employeeId) return false;
                  if (_categoryId != null && e.categoryId != _categoryId) return false;
                  if (_paymentMethod != null && e.paymentMethod != _paymentMethod) {
                    return false;
                  }
                  return true;
                }).toList();

                final report = ExpenseReportData.build(
                  startDate: range.start,
                  endDate: range.end,
                  periodLabel: label,
                  transactions: filtered,
                );

                final monthlyTotals = List<double>.filled(12, 0);
                if (_period == ReportPeriod.yearly) {
                  for (final e in filtered) {
                    monthlyTotals[e.expenseDate.month - 1] += e.amount;
                  }
                }

                final rangeKey = (
                  start: AppDateUtils.toIsoDate(range.start),
                  end: AppDateUtils.toIsoDate(range.end),
                );
                final entriesAsync = ref.watch(cashBookEntriesRangeProvider(rangeKey));
                final income = (entriesAsync.value ?? [])
                    .where((en) => !en.isOutflow && en.entryType != 'Cash Adjustment')
                    .fold<double>(0, (s, en) => s + en.amount);

                return ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  children: [
                    HeroBalanceCard(
                      label: label,
                      value: currency.format(report.totalExpenses),
                      badgeText: '${report.transactionCount} txns',
                      metrics: [
                        (label: 'Income', value: currency.format(income)),
                        (label: 'Cash exp', value: currency.format(report.cashExpenses)),
                        (label: 'Non-cash', value: currency.format(report.nonCashExpenses)),
                      ],
                      trailing: IconButton(
                        tooltip: 'Change date',
                        icon: const Icon(Icons.calendar_today_outlined,
                            color: Colors.white, size: 18),
                        onPressed: _period == ReportPeriod.custom
                            ? _pickCustomRange
                            : () async {
                                final p = await showDatePicker(
                                  context: context,
                                  initialDate: _anchor,
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime.now().add(const Duration(days: 30)),
                                );
                                if (p != null) setState(() => _anchor = p);
                              },
                      ),
                    ),
                    const SizedBox(height: 18),
                    PillSegmentedBar(
                      labels: const ['Summary', 'Breakdown', 'Table'],
                      selectedIndex: _tab,
                      onChanged: (i) => setState(() => _tab = i),
                    ),
                    const SizedBox(height: 16),
                    if (_tab == 0) ...[
                      if (_period == ReportPeriod.yearly) ...[
                        MonthlyBarChartCard(
                          title: 'Monthly trend (${range.start.year})',
                          monthlyAmounts: monthlyTotals,
                          currency: currency,
                        ),
                        const SizedBox(height: 12),
                      ],
                      BreakdownBarListCard(
                        title: 'Top categories',
                        items: report.categoryBreakdown.take(5).toList(),
                        currency: currency,
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        onPressed: () => showExportFormatSheet(
                          context,
                          title: 'Export Company Report',
                          onSelected: (f) =>
                              _export(range.start, range.end, label, report, f),
                        ),
                        icon: const Icon(Icons.ios_share_rounded, size: 18),
                        label: const Text('Export PDF, Excel or CSV'),
                      ),
                    ] else if (_tab == 1) ...[
                      BreakdownBarListCard(
                        title: 'By employee',
                        items: report.employeeBreakdown,
                        currency: currency,
                      ),
                      const SizedBox(height: 12),
                      BreakdownBarListCard(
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
                    ] else ...[
                      if (filtered.isEmpty)
                        const Card(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'No transactions in this period.',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      else
                        Card(
                          clipBehavior: Clip.antiAlias,
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: DataTable(
                              headingRowColor: WidgetStatePropertyAll(
                                AppColors.primarySoft,
                              ),
                              columns: const [
                                DataColumn(label: Text('Date')),
                                DataColumn(label: Text('Employee')),
                                DataColumn(label: Text('Category')),
                                DataColumn(label: Text('Description')),
                                DataColumn(label: Text('Method')),
                                DataColumn(label: Text('Amount'), numeric: true),
                              ],
                              rows: filtered
                                  .map(
                                    (t) => DataRow(
                                      cells: [
                                        DataCell(
                                            Text(AppDateUtils.formatShort(t.expenseDate))),
                                        DataCell(Text(t.createdByNameSnapshot)),
                                        DataCell(Text(t.categoryName)),
                                        DataCell(
                                          Text(t.description?.isNotEmpty == true
                                              ? t.description!
                                              : t.title),
                                        ),
                                        DataCell(Text(t.paymentMethod)),
                                        DataCell(
                                          Text(
                                            currency.format(t.amount),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontFeatures: AppTheme.tabularFigures,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                  .toList(),
                            ),
                          ),
                        ),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
