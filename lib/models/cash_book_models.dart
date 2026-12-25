import '../core/utils/date_utils.dart';
import 'expense_model.dart';

class CashBookEntry {
  final String id;
  final DateTime entryDate;
  final String entryType;
  final double amount;
  final String? description;
  final String createdBy;
  final String createdByNameSnapshot;
  final DateTime createdAt;

  const CashBookEntry({
    required this.id,
    required this.entryDate,
    required this.entryType,
    required this.amount,
    this.description,
    required this.createdBy,
    required this.createdByNameSnapshot,
    required this.createdAt,
  });

  bool get isOutflow =>
      entryType == 'Other Cash Outflow' ||
      (entryType == 'Cash Adjustment' && amount < 0);

  factory CashBookEntry.fromJson(Map<String, dynamic> json) {
    return CashBookEntry(
      id: json['id'] as String,
      entryDate: AppDateUtils.parseDate(json['entry_date']?.toString() ?? ''),
      entryType: (json['entry_type'] as String?) ?? 'Income',
      amount: _toDouble(json['amount']),
      description: json['description'] as String?,
      createdBy: (json['created_by'] as String?) ?? '',
      createdByNameSnapshot: (json['created_by_name_snapshot'] as String?) ?? 'Admin',
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ?? DateTime.now(),
    );
  }
}

class CashBookCategoryRow {
  final String categoryId;
  final String categoryName;
  final String iconName;
  final double totalAmount;
  final double cashAmount;
  final double nonCashAmount;
  final int transactionCount;

  const CashBookCategoryRow({
    required this.categoryId,
    required this.categoryName,
    required this.iconName,
    required this.totalAmount,
    required this.cashAmount,
    required this.nonCashAmount,
    required this.transactionCount,
  });

  factory CashBookCategoryRow.fromJson(Map<String, dynamic> json) {
    return CashBookCategoryRow(
      categoryId: (json['category_id'] as String?) ?? '',
      categoryName: (json['category_name'] as String?) ?? '',
      iconName: (json['icon_name'] as String?) ?? 'receipt_long',
      totalAmount: _toDouble(json['total_amount']),
      cashAmount: _toDouble(json['cash_amount']),
      nonCashAmount: _toDouble(json['non_cash_amount']),
      transactionCount: (json['transaction_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class CashBookPaymentMethodRow {
  final String method;
  final double totalAmount;
  final int transactionCount;

  const CashBookPaymentMethodRow({
    required this.method,
    required this.totalAmount,
    required this.transactionCount,
  });

  factory CashBookPaymentMethodRow.fromJson(Map<String, dynamic> json) {
    return CashBookPaymentMethodRow(
      method: (json['method'] as String?) ?? 'Cash',
      totalAmount: _toDouble(json['total_amount']),
      transactionCount: (json['transaction_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class DailyCashBookStatement {
  final DateTime date;
  final double openingBalance;
  final bool isManualOverride;
  final String? overrideReason;
  final double income;
  final double returnCash;
  final double cashCustomer;
  final double otherReceipts;
  final double totalReceipts;
  final double cashAdjustments;
  final double otherCashOutflows;
  final double totalAvailableCash;
  final double totalExpenses;
  final double cashExpenses;
  final double nonCashExpenses;
  final double categorySum;
  final double discrepancy;
  final double closingCashBalance;
  final List<CashBookCategoryRow> categories;
  final List<CashBookPaymentMethodRow> paymentMethods;
  final List<CashBookEntry> entries;
  final List<ExpenseModel> expenses;

  const DailyCashBookStatement({
    required this.date,
    required this.openingBalance,
    required this.isManualOverride,
    this.overrideReason,
    required this.income,
    required this.returnCash,
    required this.cashCustomer,
    required this.otherReceipts,
    required this.totalReceipts,
    required this.cashAdjustments,
    required this.otherCashOutflows,
    required this.totalAvailableCash,
    required this.totalExpenses,
    required this.cashExpenses,
    required this.nonCashExpenses,
    required this.categorySum,
    required this.discrepancy,
    required this.closingCashBalance,
    required this.categories,
    required this.paymentMethods,
    required this.entries,
    required this.expenses,
  });

  bool get hasDiscrepancy => discrepancy.abs() > 0.009;

  factory DailyCashBookStatement.fromJson(Map<String, dynamic> json) {
    final cats = (json['categories'] as List<dynamic>? ?? [])
        .map((e) => CashBookCategoryRow.fromJson(e as Map<String, dynamic>))
        .toList();
    final pms = (json['payment_methods'] as List<dynamic>? ?? [])
        .map((e) => CashBookPaymentMethodRow.fromJson(e as Map<String, dynamic>))
        .toList();
    final ens = (json['entries'] as List<dynamic>? ?? [])
        .map((e) => CashBookEntry.fromJson(e as Map<String, dynamic>))
        .toList();
    final exps = (json['expenses'] as List<dynamic>? ?? [])
        .map((e) => ExpenseModel.fromJson(e as Map<String, dynamic>))
        .toList();

    return DailyCashBookStatement(
      date: AppDateUtils.parseDate(json['date']?.toString() ?? ''),
      openingBalance: _toDouble(json['opening_balance']),
      isManualOverride: (json['is_manual_override'] as bool?) ?? false,
      overrideReason: json['override_reason'] as String?,
      income: _toDouble(json['income']),
      returnCash: _toDouble(json['return_cash']),
      cashCustomer: _toDouble(json['cash_customer']),
      otherReceipts: _toDouble(json['other_receipts']),
      totalReceipts: _toDouble(json['total_receipts']),
      cashAdjustments: _toDouble(json['cash_adjustments']),
      otherCashOutflows: _toDouble(json['other_cash_outflows']),
      totalAvailableCash: _toDouble(json['total_available_cash']),
      totalExpenses: _toDouble(json['total_expenses']),
      cashExpenses: _toDouble(json['cash_expenses']),
      nonCashExpenses: _toDouble(json['non_cash_expenses']),
      categorySum: _toDouble(json['category_sum']),
      discrepancy: _toDouble(json['discrepancy']),
      closingCashBalance: _toDouble(json['closing_cash_balance']),
      categories: cats,
      paymentMethods: pms,
      entries: ens,
      expenses: exps,
    );
  }
}

class CashBookHistoryItem {
  final DateTime date;
  final double openingBalance;
  final double totalReceipts;
  final double cashAdjustments;
  final double otherCashOutflows;
  final double totalExpenses;
  final double cashExpenses;
  final double nonCashExpenses;
  final double closingCashBalance;
  final int transactionCount;

  const CashBookHistoryItem({
    required this.date,
    required this.openingBalance,
    required this.totalReceipts,
    required this.cashAdjustments,
    required this.otherCashOutflows,
    required this.totalExpenses,
    required this.cashExpenses,
    required this.nonCashExpenses,
    required this.closingCashBalance,
    required this.transactionCount,
  });

  factory CashBookHistoryItem.fromJson(Map<String, dynamic> json) {
    return CashBookHistoryItem(
      date: AppDateUtils.parseDate(json['date']?.toString() ?? ''),
      openingBalance: _toDouble(json['opening_balance']),
      totalReceipts: _toDouble(json['total_receipts']),
      cashAdjustments: _toDouble(json['cash_adjustments']),
      otherCashOutflows: _toDouble(json['other_cash_outflows']),
      totalExpenses: _toDouble(json['total_expenses']),
      cashExpenses: _toDouble(json['cash_expenses']),
      nonCashExpenses: _toDouble(json['non_cash_expenses']),
      closingCashBalance: _toDouble(json['closing_cash_balance']),
      transactionCount: (json['transaction_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class OpeningBalanceAuditEntry {
  final String id;
  final DateTime balanceDate;
  final double? oldBalance;
  final double newBalance;
  final String reason;
  final String changedByName;
  final DateTime changedAt;

  const OpeningBalanceAuditEntry({
    required this.id,
    required this.balanceDate,
    this.oldBalance,
    required this.newBalance,
    required this.reason,
    required this.changedByName,
    required this.changedAt,
  });

  factory OpeningBalanceAuditEntry.fromJson(Map<String, dynamic> json) {
    return OpeningBalanceAuditEntry(
      id: json['id'] as String,
      balanceDate: AppDateUtils.parseDate(json['balance_date']?.toString() ?? ''),
      oldBalance: json['old_balance'] == null ? null : _toDouble(json['old_balance']),
      newBalance: _toDouble(json['new_balance']),
      reason: (json['reason'] as String?) ?? '',
      changedByName: (json['changed_by_name_snapshot'] as String?) ?? 'Admin',
      changedAt: DateTime.tryParse(json['changed_at']?.toString() ?? '') ?? DateTime.now(),
    );
  }
}

double _toDouble(dynamic value) {
  if (value == null) return 0.0;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString()) ?? 0.0;
}
