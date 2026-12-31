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
  int _tab = 0; // 0 = Overview, 1 = Transactions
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

      await ExportService.shareFile(
        file,
        subject: 'Expensey Report (${report.periodLabel})',
      );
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
              tooltip: 'Export',
              icon: const Icon(Icons.ios_share_rounded, size: 21),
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
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  children: [
                    HeroBalanceCard(
                      label: label,
                      value: currency.format(report.totalExpenses),
                      badgeText: '${report.transactionCount} txns',
                      metrics: [
                        (label: 'Cash', value: currency.format(report.cashExpenses)),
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
                      labels: const ['Overview', 'Transactions'],
                      selectedIndex: _tab,
                      onChanged: (i) => setState(() => _tab = i),
                    ),
                    const SizedBox(height: 16),
                    if (_tab == 0) ...[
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
                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        onPressed: () => showExportFormatSheet(
                          context,
                          title: 'Export My Report',
                          onSelected: (f) => _export(report, f),
                        ),
                        icon: const Icon(Icons.ios_share_rounded, size: 18),
                        label: const Text('Export PDF, Excel or CSV'),
                      ),
                    ] else if (filtered.isEmpty)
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
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
