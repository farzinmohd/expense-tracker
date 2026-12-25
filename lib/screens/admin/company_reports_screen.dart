import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/charts.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/report_models.dart';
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
  bool _exporting = false;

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

    final range = _period.rangeFor(
      _anchor,
      customStart: _customStart,
      customEnd: _customEnd,
    );
    final label = AppDateUtils.formatRange(range.start, range.end);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Company Reports'),
        actions: [
          if (_exporting)
            const Padding(
              padding: EdgeInsets.all(14),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            IconButton(
              tooltip: 'Export Company Report',
              icon: const Icon(Icons.download_outlined),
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
        ],
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: Row(
              children: [
                for (final p in ReportPeriod.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(p.label),
                      selected: _period == p,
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: _period == ReportPeriod.custom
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
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        child: Row(
                          children: [
                            const Icon(Icons.date_range_outlined, size: 17),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                label,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600, fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Inline filters
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(
              children: [
                DropdownButton<String?>(
                  value: _employeeId,
                  hint: const Text('All Employees'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('All Employees')),
                    ...profiles.map(
                      (p) => DropdownMenuItem(value: p.id, child: Text(p.fullName)),
                    ),
                  ],
                  onChanged: (v) => setState(() => _employeeId = v),
                ),
                const SizedBox(width: 12),
                DropdownButton<String?>(
                  value: _categoryId,
                  hint: const Text('All Categories'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('All Categories')),
                    ...categories.map(
                      (c) => DropdownMenuItem(value: c.id, child: Text(c.name)),
                    ),
                  ],
                  onChanged: (v) => setState(() => _categoryId = v),
                ),
                const SizedBox(width: 12),
                DropdownButton<String?>(
                  value: _paymentMethod,
                  hint: const Text('All Methods'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('All Methods')),
                    ...AppConstants.paymentMethods.map(
                      (m) => DropdownMenuItem(value: m, child: Text(m)),
                    ),
                  ],
                  onChanged: (v) => setState(() => _paymentMethod = v),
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

                // Monthly bar data for yearly view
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
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  children: [
                    GridView.count(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: 2,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 1.5,
                      children: [
                        StatCard(
                          label: 'Total Expenses',
                          value: currency.format(report.totalExpenses),
                          icon: Icons.payments_outlined,
                          color: const Color(0xFFDC2626),
                        ),
                        StatCard(
                          label: 'Total Income',
                          value: currency.format(income),
                          icon: Icons.arrow_downward,
                          color: const Color(0xFF15803D),
                        ),
                        StatCard(
                          label: 'Cash Expenses',
                          value: currency.format(report.cashExpenses),
                          icon: Icons.money_outlined,
                          color: const Color(0xFF0F766E),
                        ),
                        StatCard(
                          label: 'Transactions',
                          value: '${report.transactionCount}',
                          icon: Icons.receipt_long_outlined,
                          color: const Color(0xFF2563EB),
                        ),
                      ],
                    ),
                    if (_period == ReportPeriod.yearly) ...[
                      const SizedBox(height: 12),
                      MonthlyBarChartCard(
                        title: 'Month-wise Expenses (${range.start.year})',
                        monthlyAmounts: monthlyTotals,
                        currency: currency,
                      ),
                    ],
                    const SizedBox(height: 12),
                    BreakdownBarListCard(
                      title: 'Employee-wise Totals',
                      items: report.employeeBreakdown,
                      currency: currency,
                    ),
                    const SizedBox(height: 12),
                    BreakdownBarListCard(
                      title: 'Category-wise Totals',
                      items: report.categoryBreakdown,
                      currency: currency,
                    ),
                    const SizedBox(height: 12),
                    BreakdownBarListCard(
                      title: 'Payment Method Summary',
                      items: report.paymentMethodBreakdown,
                      currency: currency,
                      colorBuilder: AppConstants.colorForPaymentMethod,
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      onPressed: () => showExportFormatSheet(
                        context,
                        title: 'Export Company Report',
                        onSelected: (f) =>
                            _export(range.start, range.end, label, report, f),
                      ),
                      icon: const Icon(Icons.share_outlined),
                      label: const Text('Export PDF / Excel / CSV'),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Detailed Transactions (${filtered.length})',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Card(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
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
                                    DataCell(Text(AppDateUtils.formatShort(t.expenseDate))),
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
                                            fontWeight: FontWeight.w700),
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
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
