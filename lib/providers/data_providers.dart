import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/utils/date_utils.dart';
import '../models/cash_book_models.dart';
import '../models/category_model.dart';
import '../models/expense_model.dart';
import '../models/recurring_expense_model.dart';
import '../models/user_profile.dart';
import '../services/cash_book_service.dart';
import '../services/category_service.dart';
import '../services/expense_service.dart';
import '../services/recurring_expense_service.dart';
import '../services/user_management_service.dart';
import 'auth_provider.dart';

final categoryServiceProvider = Provider<CategoryService>((ref) => CategoryService());
final expenseServiceProvider = Provider<ExpenseService>((ref) => ExpenseService());
final userManagementServiceProvider =
    Provider<UserManagementService>((ref) => UserManagementService());
final cashBookServiceProvider = Provider<CashBookService>((ref) => CashBookService());
final recurringExpenseServiceProvider =
    Provider<RecurringExpenseService>((ref) => RecurringExpenseService());

/// Incrementing this counter refreshes all expenses, dashboards, reports, and cash books immediately.
class DataRefreshController extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state = state + 1;
}

final dataRefreshProvider =
    NotifierProvider<DataRefreshController, int>(DataRefreshController.new);

final activeCategoriesProvider = FutureProvider<List<CategoryModel>>((ref) async {
  ref.watch(dataRefreshProvider);
  final auth = ref.watch(authControllerProvider);
  if (auth.status != AuthStatus.authenticated) return [];
  return ref.read(categoryServiceProvider).fetchCategories(includeInactive: false);
});

final allCategoriesProvider = FutureProvider<List<CategoryModel>>((ref) async {
  ref.watch(dataRefreshProvider);
  final auth = ref.watch(authControllerProvider);
  if (auth.status != AuthStatus.authenticated || !auth.isAdmin) return [];
  return ref.read(categoryServiceProvider).fetchCategories(includeInactive: true);
});

final allProfilesProvider = FutureProvider<List<UserProfile>>((ref) async {
  ref.watch(dataRefreshProvider);
  final auth = ref.watch(authControllerProvider);
  if (auth.status != AuthStatus.authenticated || !auth.isAdmin) return [];
  return ref.read(userManagementServiceProvider).fetchAllProfiles();
});

/// All visible expenses (RLS enforces own-only for employees, all for admins).
final yearExpensesProvider = FutureProvider.family<List<ExpenseModel>, int>((ref, year) async {
  ref.watch(dataRefreshProvider);
  final auth = ref.watch(authControllerProvider);
  if (auth.status != AuthStatus.authenticated) return [];
  return ref.read(expenseServiceProvider).fetchExpenses(
        startDate: DateTime(year, 1, 1),
        endDate: DateTime(year, 12, 31),
      );
});

/// All accessible expenses (for full history searches/filters).
final allExpensesProvider = FutureProvider<List<ExpenseModel>>((ref) async {
  ref.watch(dataRefreshProvider);
  final auth = ref.watch(authControllerProvider);
  if (auth.status != AuthStatus.authenticated) return [];
  return ref.read(expenseServiceProvider).fetchExpenses();
});

/// Admin Daily Cash Book statement for a specific date.
final dailyCashBookProvider =
    FutureProvider.family<DailyCashBookStatement, String>((ref, isoDate) async {
  ref.watch(dataRefreshProvider);
  final date = AppDateUtils.parseDate(isoDate);
  return ref.read(cashBookServiceProvider).getDailyStatement(date);
});

/// Admin Cash Book history for a date range.
final cashBookHistoryProvider = FutureProvider.family<List<CashBookHistoryItem>,
    ({String start, String end})>((ref, range) async {
  ref.watch(dataRefreshProvider);
  return ref.read(cashBookServiceProvider).getHistory(
        startDate: AppDateUtils.parseDate(range.start),
        endDate: AppDateUtils.parseDate(range.end),
      );
});

/// Admin Cash Book entries for a date range (used by Company Reports).
final cashBookEntriesRangeProvider = FutureProvider.family<List<CashBookEntry>,
    ({String start, String end})>((ref, range) async {
  ref.watch(dataRefreshProvider);
  final auth = ref.watch(authControllerProvider);
  if (auth.status != AuthStatus.authenticated || !auth.isAdmin) return [];
  return ref.read(cashBookServiceProvider).fetchEntriesForRange(
        startDate: AppDateUtils.parseDate(range.start),
        endDate: AppDateUtils.parseDate(range.end),
      );
});

final recurringExpensesProvider =
    FutureProvider<List<RecurringExpenseModel>>((ref) async {
  ref.watch(dataRefreshProvider);
  final auth = ref.watch(authControllerProvider);
  if (auth.status != AuthStatus.authenticated || !auth.isAdmin) return [];
  return ref.read(recurringExpenseServiceProvider).fetchAll();
});
