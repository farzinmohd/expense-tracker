import 'package:expensey/core/constants/currency_config.dart';
import 'package:expensey/core/utils/validators.dart';
import 'package:expensey/models/cash_book_models.dart';
import 'package:expensey/models/expense_model.dart';
import 'package:expensey/models/report_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CurrencyConfig formatting', () {
    test('formats INR using Indian grouping', () {
      expect(CurrencyConfig.inr.format(125000.5), '₹ 1,25,000.50');
    });

    test('formats USD and Arabian currencies accurately', () {
      expect(CurrencyConfig.usd.format(1250.5), '\$ 1,250.50');
      expect(CurrencyConfig.sar.format(500), 'SAR 500.00');
      expect(CurrencyConfig.aed.format(1000.25), 'AED 1,000.25');
      expect(CurrencyConfig.kwd.format(12.5), 'KWD 12.500');
      expect(CurrencyConfig.bhd.format(7.125), 'BHD 7.125');
      expect(CurrencyConfig.omr.format(3.2), 'OMR 3.200');
    });
  });

  group('AppValidators.validateGmail', () {
    test('accepts valid @gmail.com addresses case-insensitively', () {
      expect(AppValidators.validateGmail('rootadm@gmail.com'), isNull);
      expect(AppValidators.validateGmail('John.Doe+1@GMAIL.COM'), isNull);
    });

    test('rejects non-gmail and malformed addresses', () {
      expect(AppValidators.validateGmail(''), isNotNull);
      expect(AppValidators.validateGmail('admin@company.com'), isNotNull);
      expect(AppValidators.validateGmail('admin@gmail.co'), isNotNull);
      expect(AppValidators.validateGmail('not-an-email'), isNotNull);
    });
  });

  group('ExpenseFilter & ReportData', () {
    final items = [
      ExpenseModel(
        id: '1',
        title: 'Lunch',
        amount: 200,
        categoryId: 'c1',
        categoryName: 'Food',
        expenseDate: DateTime(2026, 12, 21),
        paymentMethod: 'Cash',
        createdBy: 'u1',
        createdByNameSnapshot: 'John',
        createdAt: DateTime(2026, 12, 21, 13),
        updatedAt: DateTime(2026, 12, 21, 13),
      ),
      ExpenseModel(
        id: '2',
        title: 'Fuel',
        amount: 100,
        categoryId: 'c2',
        categoryName: 'Petrol',
        expenseDate: DateTime(2026, 12, 21),
        paymentMethod: 'UPI',
        createdBy: 'u1',
        createdByNameSnapshot: 'John',
        createdAt: DateTime(2026, 12, 21, 15),
        updatedAt: DateTime(2026, 12, 21, 15),
      ),
      ExpenseModel(
        id: '3',
        title: 'Breakfast',
        amount: 120,
        categoryId: 'c1',
        categoryName: 'Food',
        expenseDate: DateTime(2026, 12, 21),
        paymentMethod: 'Cash',
        createdBy: 'u2',
        createdByNameSnapshot: 'Albin',
        createdAt: DateTime(2026, 12, 21, 9),
        updatedAt: DateTime(2026, 12, 21, 9),
      ),
    ];

    test('computes cash vs non-cash totals correctly', () {
      final report = ExpenseReportData.build(
        startDate: DateTime(2026, 12, 1),
        endDate: DateTime(2026, 12, 31),
        periodLabel: 'Dec 2026',
        transactions: items,
      );
      expect(report.totalExpenses, 420);
      expect(report.cashExpenses, 320);
      expect(report.nonCashExpenses, 100);
      expect(report.transactionCount, 3);
      expect(report.categoryBreakdown.first.label, 'Food');
      expect(report.categoryBreakdown.first.amount, 320);
    });

    test('filters and sorts expenses accurately', () {
      const f = ExpenseFilter(
        paymentMethod: 'Cash',
        sort: ExpenseSort.highestAmount,
      );
      final res = f.apply(items);
      expect(res.length, 2);
      expect(res.first.title, 'Lunch');
    });

    test('detects Daily Cash Book discrepancy when sums differ', () {
      final st = DailyCashBookStatement.fromJson({
        'date': '2026-12-17',
        'opening_balance': 2128.90,
        'is_manual_override': false,
        'income': 8000,
        'return_cash': 0,
        'cash_customer': 0,
        'other_receipts': 0,
        'total_receipts': 8000,
        'cash_adjustments': 0,
        'other_cash_outflows': 0,
        'total_available_cash': 10128.90,
        'total_expenses': 7762,
        'cash_expenses': 7762,
        'non_cash_expenses': 0,
        'category_sum': 7700,
        'discrepancy': 62,
        'closing_cash_balance': 2366.90,
        'categories': [],
        'payment_methods': [],
        'entries': [],
        'expenses': [],
      });
      expect(st.hasDiscrepancy, isTrue);
      expect(st.discrepancy, 62);
    });
  });
}
