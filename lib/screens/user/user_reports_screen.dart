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
import '../../services/export_service.dart';
import '../../services/supabase_service.dart';
import '../shared/expense_detail_screen.dart';
import '../shared/export_report_sheet.dart';

class UserReportsScreen extends ConsumerStatefulWidget {
  const UserReportsScreen({super.key});

  @override
  ConsumerState<UserReportsScreen> createState() => _UserReportsScreenState();
}

class _UserReportsScreenState extends ConsumerState<UserReportsScreen> {
  ReportPeriod _period = ReportPeriod.monthly;
  DateTime _anchor = AppDateUtils.dateOnly(DateTime.now());
  DateTime? _customStart;
  DateTime? _customEnd;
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

  Future<void> _export(ExpenseReportData report, ExportFormat format) async {
    setState(() => _exporting = true);
    try {
      final profile = ref.read(authControllerProvider).profile;
      final company = await ref.read(companySettingsProvider.future);
      final currency = ref.read(currencyProvider);

      final file = switch (format) {
        ExportFormat.pdf => await ExportService.generateExpenseReportPdf(
            report: report,
            company: company,
            currency: currency,
            reportTitle: 'Employee Expense Report',
            employeeName: profile?.fullName,
          ),
        ExportFormat.csv => await ExportService.generateExpenseReportCsv(
            report: report,
            currency: currency,
            filenamePrefix: 'Expensey_MyReport',
          ),
        ExportFormat.excel => await ExportService.generateExpenseReportExcel(
            report: report,
            company: company,
            currency: currency,
            filenamePrefix: 'Expensey_MyReport',
            employeeName: profile?.fullName,
          ),
      };

      await ExportService.shareFile(file, subject: 'Expensey Report (${report.periodLabel})');
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, SupabaseService.friendlyError(e), isError: true);
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final expensesAsync = ref.watch(allExpensesProvider);
    final currency = ref.watch(currencyProvider);
    final range = _period.rangeFor(
      _anchor,
      customStart: _customStart,
      customEnd: _customEnd,
    );
    final label = AppDateUtils.formatRange(range.start, range.end);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Reports'),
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
              tooltip: 'Export Report',
              icon: const Icon(Icons.download_outlined),
              onPressed: () {
                final list = expensesAsync.value;
                if (list == null) return;
                final periodList = list
                    .where((e) =>
                        !e.expenseDate.isBefore(range.start) &&
                        !e.expenseDate.isAfter(range.end))
                    .toList();
                final report = ExpenseReportData.build(
                  startDate: range.start,
                  endDate: range.end,
                  periodLabel: label,
                  transactions: periodList,
                );
                showExportFormatSheet(
                  context,
                  title: 'Export My Report',
                  onSelected: (f) => _export(report, f),
                );
              },
            ),
        ],
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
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
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    children: [
                      const Icon(Icons.date_range_outlined, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          label,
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
            child: expensesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => ErrorStateView(
                message: SupabaseService.friendlyError(err),
                onRetry: () => ref.read(dataRefreshProvider.notifier).bump(),
              ),
              data: (all) {
                final filtered = all
                    .where((e) =>
                        !e.expenseDate.isBefore(range.start) &&
                        !e.expenseDate.isAfter(range.end))
                    .toList();
                final report = ExpenseReportData.build(
                  startDate: range.start,
                  endDate: range.end,
                  periodLabel: label,
                  transactions: filtered,
                );

                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: StatCard(
                            label: 'Total Expenses',
                            value: currency.format(report.totalExpenses),
                            icon: Icons.payments_outlined,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: StatCard(
                            label: 'Transactions',
                            value: '${report.transactionCount}',
                            icon: Icons.receipt_long_outlined,
                            color: const Color(0xFF0D9488),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    BreakdownBarListCard(
                      title: 'Category Summary',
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
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => showExportFormatSheet(
                        context,
                        title: 'Export My Report',
                        onSelected: (f) => _export(report, f),
                      ),
                      icon: const Icon(Icons.share_outlined),
                      label: const Text('Download / Share PDF, Excel or CSV'),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Detailed Transactions (${filtered.length})',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 8),
                    if (filtered.isEmpty)
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(20),
                          child: Text(
                            'No transactions in this period.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    else
                      for (final e in filtered) ...[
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
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
