import 'cash_book_models.dart';
import 'expense_model.dart';

class BreakdownItem {
  final String label;
  final double amount;
  final int count;
  final String? id;

  const BreakdownItem({
    required this.label,
    required this.amount,
    required this.count,
    this.id,
  });
}

class ExpenseReportData {
  final DateTime startDate;
  final DateTime endDate;
  final String periodLabel;
  final List<ExpenseModel> transactions;
  final List<CashBookEntry> cashBookEntries;
  final double totalExpenses;
  final double cashExpenses;
  final double nonCashExpenses;
  final double totalIncome;
  final List<BreakdownItem> categoryBreakdown;
  final List<BreakdownItem> paymentMethodBreakdown;
  final List<BreakdownItem> employeeBreakdown;
  final List<BreakdownItem> dailyTotals;
  final List<BreakdownItem> monthlyTotals;

  const ExpenseReportData({
    required this.startDate,
    required this.endDate,
    required this.periodLabel,
    required this.transactions,
    this.cashBookEntries = const [],
    required this.totalExpenses,
    required this.cashExpenses,
    required this.nonCashExpenses,
    this.totalIncome = 0,
    required this.categoryBreakdown,
    required this.paymentMethodBreakdown,
    required this.employeeBreakdown,
    required this.dailyTotals,
    required this.monthlyTotals,
  });

  int get transactionCount => transactions.length;

  factory ExpenseReportData.build({
    required DateTime startDate,
    required DateTime endDate,
    required String periodLabel,
    required List<ExpenseModel> transactions,
    List<CashBookEntry> cashBookEntries = const [],
  }) {
    double total = 0;
    double cash = 0;
    double nonCash = 0;

    final catMap = <String, _Agg>{};
    final pmMap = <String, _Agg>{};
    final empMap = <String, _Agg>{};
    final dayMap = <String, _Agg>{};
    final monthMap = <String, _Agg>{};

    for (final e in transactions) {
      total += e.amount;
      if (e.isCash) {
        cash += e.amount;
      } else {
        nonCash += e.amount;
      }

      catMap.putIfAbsent(e.categoryName, () => _Agg(id: e.categoryId)).add(e.amount);
      pmMap.putIfAbsent(e.paymentMethod, () => _Agg()).add(e.amount);
      empMap
          .putIfAbsent(e.createdByNameSnapshot, () => _Agg(id: e.createdBy))
          .add(e.amount);

      final dayKey =
          '${e.expenseDate.year}-${e.expenseDate.month.toString().padLeft(2, '0')}-${e.expenseDate.day.toString().padLeft(2, '0')}';
      dayMap.putIfAbsent(dayKey, () => _Agg()).add(e.amount);

      final monthKey =
          '${e.expenseDate.year}-${e.expenseDate.month.toString().padLeft(2, '0')}';
      monthMap.putIfAbsent(monthKey, () => _Agg()).add(e.amount);
    }

    double income = 0;
    for (final entry in cashBookEntries) {
      if (entry.entryType == 'Income' ||
          entry.entryType == 'Return Cash' ||
          entry.entryType == 'Cash Customer' ||
          entry.entryType == 'Other Receipts') {
        income += entry.amount;
      }
    }

    List<BreakdownItem> toSortedDesc(Map<String, _Agg> m) {
      final list = m.entries
          .map((e) => BreakdownItem(
                label: e.key,
                amount: e.value.amount,
                count: e.value.count,
                id: e.value.id,
              ))
          .toList();
      list.sort((a, b) => b.amount.compareTo(a.amount));
      return list;
    }

    List<BreakdownItem> toSortedKeyAsc(Map<String, _Agg> m) {
      final keys = m.keys.toList()..sort();
      return keys
          .map((k) => BreakdownItem(
                label: k,
                amount: m[k]!.amount,
                count: m[k]!.count,
              ))
          .toList();
    }

    return ExpenseReportData(
      startDate: startDate,
      endDate: endDate,
      periodLabel: periodLabel,
      transactions: transactions,
      cashBookEntries: cashBookEntries,
      totalExpenses: total,
      cashExpenses: cash,
      nonCashExpenses: nonCash,
      totalIncome: income,
      categoryBreakdown: toSortedDesc(catMap),
      paymentMethodBreakdown: toSortedDesc(pmMap),
      employeeBreakdown: toSortedDesc(empMap),
      dailyTotals: toSortedKeyAsc(dayMap),
      monthlyTotals: toSortedKeyAsc(monthMap),
    );
  }
}

class _Agg {
  final String? id;
  double amount = 0;
  int count = 0;
  _Agg({this.id});
  void add(double v) {
    amount += v;
    count++;
  }
}
