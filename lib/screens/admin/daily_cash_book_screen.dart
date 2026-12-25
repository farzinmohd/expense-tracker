import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/cash_book_models.dart';
import '../../providers/data_providers.dart';
import '../../providers/settings_provider.dart';
import '../../services/export_service.dart';
import '../../services/supabase_service.dart';
import '../shared/expense_detail_screen.dart';
import '../shared/export_report_sheet.dart';
import 'add_cash_book_entry_screen.dart';
import 'cash_book_history_screen.dart';

class DailyCashBookScreen extends ConsumerStatefulWidget {
  final DateTime? initialDate;

  const DailyCashBookScreen({super.key, this.initialDate});

  @override
  ConsumerState<DailyCashBookScreen> createState() => _DailyCashBookScreenState();
}

class _DailyCashBookScreenState extends ConsumerState<DailyCashBookScreen> {
  late DateTime _selectedDate;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _selectedDate = AppDateUtils.dateOnly(widget.initialDate ?? DateTime.now());
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (picked != null) {
      setState(() => _selectedDate = AppDateUtils.dateOnly(picked));
    }
  }

  Future<void> _overrideOpeningBalance(DailyCashBookStatement statement) async {
    final amountCtrl = TextEditingController(
      text: statement.openingBalance.toStringAsFixed(2),
    );
    final reasonCtrl = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Set / Correct Opening Balance'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Date: ${AppDateUtils.formatSlash(_selectedDate)}\nThis change will be recorded in the audit log and automatically roll forward to future dates.',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: amountCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
              decoration: const InputDecoration(labelText: 'Opening Balance Amount *'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonCtrl,
              decoration: const InputDecoration(
                labelText: 'Reason for Change *',
                hintText: 'e.g., Initial cash balance or cash count correction',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved == true) {
      final val = double.tryParse(amountCtrl.text.trim());
      if (val == null) {
        if (mounted) showAppSnackBar(context, 'Enter a valid numeric balance.', isError: true);
        return;
      }
      if (reasonCtrl.text.trim().isEmpty) {
        if (mounted) showAppSnackBar(context, 'Please provide a reason for audit tracking.', isError: true);
        return;
      }
      try {
        await ref.read(cashBookServiceProvider).setOpeningBalance(
              date: _selectedDate,
              amount: val,
              reason: reasonCtrl.text,
            );
        ref.read(dataRefreshProvider.notifier).bump();
        if (mounted) showAppSnackBar(context, 'Opening balance updated.');
      } catch (e) {
        if (mounted) {
          showAppSnackBar(context, SupabaseService.friendlyError(e), isError: true);
        }
      }
    }
  }

  Future<void> _showAuditLog() async {
    try {
      final logs = await ref
          .read(cashBookServiceProvider)
          .fetchOpeningBalanceAudit(_selectedDate);
      final currency = ref.read(currencyProvider);
      if (!mounted) return;
      showModalBottomSheet(
        context: context,
        showDragHandle: true,
        builder: (ctx) => ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            Text(
              'Opening Balance Audit Log',
              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            if (logs.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('No manual opening balance changes recorded for this date.'),
              )
            else
              for (final log in logs)
                ListTile(
                  leading: const Icon(Icons.history),
                  title: Text(
                    '${log.oldBalance == null ? '-' : currency.format(log.oldBalance!)}  →  ${currency.format(log.newBalance)}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${log.reason}\nBy ${log.changedByName} • ${AppDateUtils.formatDateTime(log.changedAt)}',
                  ),
                  isThreeLine: true,
                ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) showAppSnackBar(context, SupabaseService.friendlyError(e), isError: true);
    }
  }

  Future<void> _showCategoryTransactions(
    CashBookCategoryRow cat,
    DailyCashBookStatement statement,
  ) async {
    final currency = ref.read(currencyProvider);
    final items =
        statement.expenses.where((e) => e.categoryId == cat.categoryId).toList();
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Text(
            '${cat.categoryName} (${items.length})',
            style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          Text(
            'Total: ${currency.format(cat.totalAmount)}  •  Cash: ${currency.format(cat.cashAmount)}  •  Non-cash: ${currency.format(cat.nonCashAmount)}',
            style: Theme.of(ctx).textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Text('No expenses recorded in this category today.'),
            )
          else
            for (final e in items)
              ListTile(
                leading: Icon(AppConstants.iconForPaymentMethod(e.paymentMethod)),
                title: Text(e.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(
                  '${e.createdByNameSnapshot} • ${e.paymentMethod}${e.description != null ? ' • ${e.description}' : ''}',
                ),
                trailing: Text(
                  currency.format(e.amount),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ExpenseDetailScreen(expense: e, isAdminMode: true),
                    ),
                  );
                },
              ),
        ],
      ),
    );
  }

  Future<void> _export(DailyCashBookStatement statement, ExportFormat format) async {
    setState(() => _exporting = true);
    try {
      final company = await ref.read(companySettingsProvider.future);
      final currency = ref.read(currencyProvider);
      final file = switch (format) {
        ExportFormat.pdf => await ExportService.generateCashBookPdf(
            statement: statement,
            company: company,
            currency: currency,
          ),
        ExportFormat.csv => await ExportService.generateCashBookCsv(
            statement: statement,
            currency: currency,
          ),
        ExportFormat.excel => await ExportService.generateCashBookExcel(
            statement: statement,
            company: company,
            currency: currency,
          ),
      };
      await ExportService.shareFile(
        file,
        subject: 'Daily Cash Book (${AppDateUtils.formatSlash(statement.date)})',
      );
    } catch (e) {
      if (mounted) showAppSnackBar(context, SupabaseService.friendlyError(e), isError: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isoDate = AppDateUtils.toIsoDate(_selectedDate);
    final statementAsync = ref.watch(dailyCashBookProvider(isoDate));
    final currency = ref.watch(currencyProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daily Cash Book'),
        actions: [
          IconButton(
            tooltip: 'Cash Book History',
            icon: const Icon(Icons.history),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const CashBookHistoryScreen()),
            ),
          ),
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
              tooltip: 'Export Statement',
              icon: const Icon(Icons.download_outlined),
              onPressed: () {
                final st = statementAsync.value;
                if (st == null) return;
                showExportFormatSheet(
                  context,
                  title: 'Export Daily Cash Book',
                  onSelected: (f) => _export(st, f),
                );
              },
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'cash_book_add_entry',
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => AddCashBookEntryScreen(initialDate: _selectedDate),
          ),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Add Income / Receipt'),
      ),
      body: Column(
        children: [
          // Date switcher bar
          Container(
            color: theme.colorScheme.surface,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => setState(
                    () => _selectedDate = _selectedDate.subtract(const Duration(days: 1)),
                  ),
                ),
                Expanded(
                  child: InkWell(
                    onTap: _pickDate,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.calendar_today_outlined, size: 16),
                          const SizedBox(width: 8),
                          Text(
                            AppDateUtils.displayWeekday.format(_selectedDate),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => setState(
                    () => _selectedDate = _selectedDate.add(const Duration(days: 1)),
                  ),
                ),
              ],
            ),
          ),
          const Divider(),
          Expanded(
            child: statementAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => ErrorStateView(
                message: SupabaseService.friendlyError(err),
                onRetry: () => ref.read(dataRefreshProvider.notifier).bump(),
              ),
              data: (st) => RefreshIndicator(
                onRefresh: () async => ref.read(dataRefreshProvider.notifier).bump(),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                  children: [
                    if (st.hasDiscrepancy) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.errorContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.warning_amber_rounded,
                                color: theme.colorScheme.onErrorContainer),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Discrepancy detected: category sum (${currency.format(st.categorySum)}) differs from total expenses (${currency.format(st.totalExpenses)}) by ${currency.format(st.discrepancy)}.',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: theme.colorScheme.onErrorContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    // STATEMENT HEADER & CASH INFLOWS
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'DAILY CASH BOOK',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                                Text(
                                  AppDateUtils.formatSlash(st.date),
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            const Divider(),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Opening Balance',
                                        style: TextStyle(fontWeight: FontWeight.w700),
                                      ),
                                      if (st.isManualOverride)
                                        Text(
                                          'Manual override: ${st.overrideReason ?? ''}',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: Color(0xFFB45309),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                Text(
                                  currency.format(st.openingBalance),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800, fontSize: 15),
                                ),
                                IconButton(
                                  tooltip: 'Edit Opening Balance',
                                  icon: const Icon(Icons.edit_outlined, size: 18),
                                  onPressed: () => _overrideOpeningBalance(st),
                                ),
                                IconButton(
                                  tooltip: 'View Audit Log',
                                  icon: const Icon(Icons.history, size: 18),
                                  onPressed: _showAuditLog,
                                ),
                              ],
                            ),
                            _StatementLine('Income', currency.format(st.income)),
                            _StatementLine('Return Cash', currency.format(st.returnCash)),
                            _StatementLine('Cash Customer', currency.format(st.cashCustomer)),
                            _StatementLine('Other Receipts', currency.format(st.otherReceipts)),
                            if (st.cashAdjustments != 0)
                              _StatementLine(
                                'Cash Adjustments',
                                currency.format(st.cashAdjustments, showSign: true),
                                valueColor: st.cashAdjustments >= 0
                                    ? const Color(0xFF15803D)
                                    : const Color(0xFFDC2626),
                              ),
                            const SizedBox(height: 6),
                            const Divider(),
                            const SizedBox(height: 6),
                            _StatementLine(
                              'Total Available Cash',
                              currency.format(st.totalAvailableCash),
                              bold: true,
                              valueColor: theme.colorScheme.primary,
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // EXPENSE BREAKDOWN BY CATEGORY (tap any row to view transactions!)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'EXPENSE BREAKDOWN (Tap category for details)',
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 10),
                            for (final cat in st.categories)
                              InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () => _showCategoryTransactions(cat, st),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  child: Row(
                                    children: [
                                      Icon(
                                        AppConstants.iconForCategory(cat.iconName),
                                        size: 18,
                                        color: theme.colorScheme.primary,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              cat.categoryName,
                                              style: const TextStyle(fontWeight: FontWeight.w600),
                                            ),
                                            if (cat.nonCashAmount > 0)
                                              Text(
                                                'Cash: ${currency.format(cat.cashAmount)} • Non-cash: ${currency.format(cat.nonCashAmount)}',
                                                style: theme.textTheme.labelSmall?.copyWith(
                                                  color: theme.colorScheme.onSurfaceVariant,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        currency.format(cat.totalAmount),
                                        style: const TextStyle(fontWeight: FontWeight.w700),
                                      ),
                                      const SizedBox(width: 4),
                                      const Icon(Icons.chevron_right, size: 16),
                                    ],
                                  ),
                                ),
                              ),
                            const Divider(),
                            const SizedBox(height: 8),
                            _StatementLine(
                              'Total Expenses (All Payment Methods)',
                              currency.format(st.totalExpenses),
                              bold: true,
                              valueColor: const Color(0xFFDC2626),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // CLOSING BALANCE RECONCILIATION
                    Card(
                      color: theme.colorScheme.primaryContainer.withValues(alpha: 0.35),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            _StatementLine(
                              'Total Income & Available Cash',
                              currency.format(st.totalAvailableCash),
                            ),
                            _StatementLine(
                              'Less: Cash Expenses (Physical Cash)',
                              '- ${currency.format(st.cashExpenses)}',
                              valueColor: const Color(0xFFDC2626),
                            ),
                            if (st.otherCashOutflows > 0)
                              _StatementLine(
                                'Less: Other Cash Outflows',
                                '- ${currency.format(st.otherCashOutflows)}',
                                valueColor: const Color(0xFFDC2626),
                              ),
                            _StatementLine(
                              'Non-Cash Expenses (Not Deducted)',
                              currency.format(st.nonCashExpenses),
                              valueColor: theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(height: 6),
                            const Divider(),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'CLOSING CASH BALANCE',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  currency.format(st.closingCashBalance),
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w900,
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // PAYMENT METHOD SUMMARY
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'PAYMENT METHOD SUMMARY',
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 10),
                            for (final pm in st.paymentMethods)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 5),
                                child: Row(
                                  children: [
                                    Icon(
                                      AppConstants.iconForPaymentMethod(pm.method),
                                      size: 18,
                                      color: AppConstants.colorForPaymentMethod(pm.method),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        '${pm.method} (${pm.transactionCount})',
                                        style: const TextStyle(fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                    Text(
                                      currency.format(pm.totalAmount),
                                      style: const TextStyle(fontWeight: FontWeight.w700),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),

                    if (st.entries.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'INCOME & RECEIPT ENTRIES (${st.entries.length})',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.4,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 8),
                              for (final entry in st.entries)
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(
                                    entry.entryType,
                                    style: const TextStyle(fontWeight: FontWeight.w600),
                                  ),
                                  subtitle: Text(
                                    entry.description?.isNotEmpty == true
                                        ? '${entry.description} • ${entry.createdByNameSnapshot}'
                                        : 'By ${entry.createdByNameSnapshot}',
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        currency.format(entry.amount,
                                            showSign: entry.entryType == 'Cash Adjustment'),
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: entry.isOutflow
                                              ? const Color(0xFFDC2626)
                                              : const Color(0xFF15803D),
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.delete_outline, size: 18),
                                        onPressed: () async {
                                          final ok = await showConfirmDialog(
                                            context,
                                            title: 'Delete Cash Book Entry?',
                                            message: 'Remove this ${entry.entryType} entry?',
                                          );
                                          if (ok) {
                                            await ref
                                                .read(cashBookServiceProvider)
                                                .deleteEntry(entry.id);
                                            ref.read(dataRefreshProvider.notifier).bump();
                                          }
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatementLine extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  final Color? valueColor;

  const _StatementLine(
    this.label,
    this.value, {
    this.bold = false,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}
