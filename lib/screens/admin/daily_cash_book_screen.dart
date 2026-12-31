import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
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
  int _tab = 0; // 0 = Summary, 1 = Categories, 2 = Entries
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
        title: const Text('Opening Balance'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Updates ${AppDateUtils.formatSlash(_selectedDate)} and carries forward automatically. Logged in audit history.',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            TextField(
              controller: amountCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true, signed: true),
              decoration: const InputDecoration(labelText: 'Opening Balance *'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonCtrl,
              decoration: const InputDecoration(
                labelText: 'Reason *',
                hintText: 'Initial balance or correction',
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
            style: FilledButton.styleFrom(minimumSize: const Size(0, 42)),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved == true) {
      final val = double.tryParse(amountCtrl.text.trim());
      if (val == null) {
        if (mounted) showAppSnackBar(context, 'Enter a valid amount.', isError: true);
        return;
      }
      if (reasonCtrl.text.trim().isEmpty) {
        if (mounted) showAppSnackBar(context, 'Please enter a reason.', isError: true);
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
        builder: (ctx) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            children: [
              Text(
                'Opening Balance Audit',
                style: Theme.of(ctx)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              if (logs.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text('No manual changes recorded for this date.'),
                )
              else
                SurfaceGroup(
                  children: [
                    for (final log in logs)
                      ListTile(
                        title: Text(
                          '${log.oldBalance == null ? '-' : currency.format(log.oldBalance!)} → ${currency.format(log.newBalance)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontFeatures: AppTheme.tabularFigures,
                          ),
                        ),
                        subtitle: Text(
                          '${log.reason}\n${log.changedByName} · ${AppDateUtils.formatDateTime(log.changedAt)}',
                        ),
                        isThreeLine: true,
                      ),
                  ],
                ),
            ],
          ),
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
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Text(
              '${cat.categoryName} (${items.length})',
              style: Theme.of(ctx)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 2),
            Text(
              'Total ${currency.format(cat.totalAmount)} · Cash ${currency.format(cat.cashAmount)} · Non-cash ${currency.format(cat.nonCashAmount)}',
              style: Theme.of(ctx).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text('No expenses recorded in this category today.'),
              )
            else
              SurfaceGroup(
                children: [
                  for (final e in items)
                    ListTile(
                      title: Text(e.title,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('${e.createdByNameSnapshot} · ${e.paymentMethod}'),
                      trailing: Text(
                        currency.format(e.amount),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontFeatures: AppTheme.tabularFigures,
                        ),
                      ),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                ExpenseDetailScreen(expense: e, isAdminMode: true),
                          ),
                        );
                      },
                    ),
                ],
              ),
          ],
        ),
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
        title: const Text('Cash Book'),
        actions: [
          IconButton(
            tooltip: 'History',
            icon: const Icon(Icons.history_rounded, size: 22),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const CashBookHistoryScreen()),
            ),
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
                final st = statementAsync.value;
                if (st == null) return;
                showExportFormatSheet(
                  context,
                  title: 'Export Daily Cash Book',
                  onSelected: (f) => _export(st, f),
                );
              },
            ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded, size: 21),
            onSelected: (v) {
              final st = statementAsync.value;
              if (v == 'opening' && st != null) _overrideOpeningBalance(st);
              if (v == 'audit') _showAuditLog();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'opening',
                child: Text('Edit opening balance'),
              ),
              PopupMenuItem(
                value: 'audit',
                child: Text('View audit log'),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'cash_book_add_entry',
        tooltip: 'Add Income / Receipt',
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => AddCashBookEntryScreen(initialDate: _selectedDate),
          ),
        ),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          // Minimal date switcher pill
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: Card(
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left_rounded),
                    onPressed: () => setState(
                      () => _selectedDate = _selectedDate.subtract(const Duration(days: 1)),
                    ),
                  ),
                  Expanded(
                    child: InkWell(
                      onTap: _pickDate,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          AppDateUtils.displayWeekday.format(_selectedDate),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right_rounded),
                    onPressed: () => setState(
                      () => _selectedDate = _selectedDate.add(const Duration(days: 1)),
                    ),
                  ),
                ],
              ),
            ),
          ),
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
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 96),
                  children: [
                    if (st.hasDiscrepancy) ...[
                      Container(
                        padding: const EdgeInsets.all(14),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: AppColors.negativeSoft,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.negative.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.warning_amber_rounded,
                                color: AppColors.negative, size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Discrepancy: category sum (${currency.format(st.categorySum)}) vs total (${currency.format(st.totalExpenses)}) differs by ${currency.format(st.discrepancy)}.',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.negative,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // Hero Closing Cash Balance Card
                    HeroBalanceCard(
                      label: st.isManualOverride
                          ? 'Closing cash · Manual opening'
                          : 'Closing cash balance',
                      value: currency.format(st.closingCashBalance),
                      badgeText: AppDateUtils.formatSlash(st.date),
                      metrics: [
                        (label: 'Opening', value: currency.format(st.openingBalance)),
                        (label: 'Cash in', value: currency.format(st.totalReceipts)),
                        (label: 'Cash out', value: currency.format(st.cashExpenses)),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // Clean 3-tab progressive disclosure
                    PillSegmentedBar(
                      labels: const ['Summary', 'Categories', 'Entries'],
                      selectedIndex: _tab,
                      onChanged: (i) => setState(() => _tab = i),
                    ),
                    const SizedBox(height: 16),

                    if (_tab == 0) ...[
                      SurfaceGroup(
                        children: [
                          _LedgerRow('Opening Balance', currency.format(st.openingBalance)),
                          _LedgerRow('Income', currency.format(st.income),
                              valueColor: st.income > 0 ? AppColors.positive : null),
                          _LedgerRow('Return Cash', currency.format(st.returnCash)),
                          _LedgerRow('Cash Customer', currency.format(st.cashCustomer)),
                          _LedgerRow('Other Receipts', currency.format(st.otherReceipts)),
                          if (st.cashAdjustments != 0)
                            _LedgerRow(
                              'Cash Adjustments',
                              currency.format(st.cashAdjustments, showSign: true),
                              valueColor: st.cashAdjustments >= 0
                                  ? AppColors.positive
                                  : AppColors.negative,
                            ),
                          _LedgerRow(
                            'Available Cash',
                            currency.format(st.totalAvailableCash),
                            bold: true,
                            valueColor: theme.colorScheme.primary,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      SurfaceGroup(
                        children: [
                          _LedgerRow(
                            'Cash Expenses (deducted)',
                            '- ${currency.format(st.cashExpenses)}',
                            valueColor: st.cashExpenses > 0 ? AppColors.negative : null,
                          ),
                          if (st.otherCashOutflows > 0)
                            _LedgerRow(
                              'Other Cash Outflows',
                              '- ${currency.format(st.otherCashOutflows)}',
                              valueColor: AppColors.negative,
                            ),
                          _LedgerRow(
                            'Non-Cash Expenses (info)',
                            currency.format(st.nonCashExpenses),
                          ),
                          _LedgerRow(
                            'Total Expenses (all methods)',
                            currency.format(st.totalExpenses),
                            bold: true,
                          ),
                          _LedgerRow(
                            'Closing Cash Balance',
                            currency.format(st.closingCashBalance),
                            bold: true,
                            valueColor: theme.colorScheme.primary,
                          ),
                        ],
                      ),
                    ] else if (_tab == 1) ...[
                      SurfaceGroup(
                        children: [
                          for (final cat in st.categories)
                            ListTile(
                              leading: Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  AppConstants.iconForCategory(cat.iconName),
                                  size: 18,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                              title: Text(
                                cat.categoryName,
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                              subtitle: cat.nonCashAmount > 0
                                  ? Text(
                                      'Cash ${currency.format(cat.cashAmount)} · Non-cash ${currency.format(cat.nonCashAmount)}',
                                      style: theme.textTheme.labelSmall,
                                    )
                                  : null,
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    currency.format(cat.totalAmount),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: AppTheme.tabularFigures,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(Icons.chevron_right, size: 18),
                                ],
                              ),
                              onTap: () => _showCategoryTransactions(cat, st),
                            ),
                        ],
                      ),
                    ] else ...[
                      Text(
                        'Payment methods',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SurfaceGroup(
                        children: [
                          for (final pm in st.paymentMethods)
                            _LedgerRow(
                              '${pm.method} (${pm.transactionCount})',
                              currency.format(pm.totalAmount),
                            ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Income & receipts (${st.entries.length})',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (st.entries.isEmpty)
                        const Card(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'No income or receipt entries for this day.',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      else
                        SurfaceGroup(
                          children: [
                            for (final entry in st.entries)
                              ListTile(
                                title: Text(
                                  entry.entryType,
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                                subtitle: Text(
                                  entry.description?.isNotEmpty == true
                                      ? entry.description!
                                      : 'By ${entry.createdByNameSnapshot}',
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      currency.format(
                                        entry.amount,
                                        showSign: entry.entryType == 'Cash Adjustment',
                                      ),
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: AppTheme.tabularFigures,
                                        color: entry.isOutflow
                                            ? AppColors.negative
                                            : AppColors.positive,
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline, size: 18),
                                      onPressed: () async {
                                        final ok = await showConfirmDialog(
                                          context,
                                          title: 'Delete Entry?',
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

class _LedgerRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  final Color? valueColor;

  const _LedgerRow(
    this.label,
    this.value, {
    this.bold = false,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                color: bold
                    ? theme.colorScheme.onSurface
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              color: valueColor,
              fontFeatures: AppTheme.tabularFigures,
            ),
          ),
        ],
      ),
    );
  }
}
