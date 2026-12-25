import '../core/utils/date_utils.dart';
import '../models/expense_model.dart';
import 'supabase_service.dart';

class ExpenseService {
  static const String _selectWithCategory =
      '*, categories(id, name, icon_name)';

  Future<List<ExpenseModel>> fetchExpenses({
    DateTime? startDate,
    DateTime? endDate,
    String? employeeId,
    String? categoryId,
    String? paymentMethod,
    int? limit,
  }) async {
    var query = SupabaseService.client
        .from('expenses')
        .select(_selectWithCategory);

    if (startDate != null) {
      query = query.gte('expense_date', AppDateUtils.toIsoDate(startDate));
    }
    if (endDate != null) {
      query = query.lte('expense_date', AppDateUtils.toIsoDate(endDate));
    }
    if (employeeId != null && employeeId.isNotEmpty) {
      query = query.eq('created_by', employeeId);
    }
    if (categoryId != null && categoryId.isNotEmpty) {
      query = query.eq('category_id', categoryId);
    }
    if (paymentMethod != null && paymentMethod.isNotEmpty) {
      query = query.eq('payment_method', paymentMethod);
    }

    var ordered = query
        .order('expense_date', ascending: false)
        .order('created_at', ascending: false);

    if (limit != null) {
      ordered = ordered.limit(limit);
    }

    final data = await ordered;
    return (data as List)
        .map((row) => ExpenseModel.fromJson(row as Map<String, dynamic>))
        .toList();
  }

  Future<ExpenseModel> createExpense({
    required String title,
    required double amount,
    required String categoryId,
    required DateTime expenseDate,
    required String paymentMethod,
    String? description,
    String? createdByUserId,
  }) async {
    final uid = createdByUserId ?? SupabaseService.client.auth.currentUser?.id;
    final data = await SupabaseService.client
        .from('expenses')
        .insert({
          'title': title.trim(),
          'amount': double.parse(amount.toStringAsFixed(2)),
          'category_id': categoryId,
          'expense_date': AppDateUtils.toIsoDate(expenseDate),
          'payment_method': paymentMethod,
          'description': (description?.trim().isEmpty ?? true)
              ? null
              : description!.trim(),
          'created_by': uid,
          'created_by_name_snapshot': 'Loading',
        })
        .select(_selectWithCategory)
        .single();
    return ExpenseModel.fromJson(data);
  }

  Future<ExpenseModel> updateExpense({
    required String id,
    required String title,
    required double amount,
    required String categoryId,
    required DateTime expenseDate,
    required String paymentMethod,
    String? description,
  }) async {
    final data = await SupabaseService.client
        .from('expenses')
        .update({
          'title': title.trim(),
          'amount': double.parse(amount.toStringAsFixed(2)),
          'category_id': categoryId,
          'expense_date': AppDateUtils.toIsoDate(expenseDate),
          'payment_method': paymentMethod,
          'description': (description?.trim().isEmpty ?? true)
              ? null
              : description!.trim(),
        })
        .eq('id', id)
        .select(_selectWithCategory)
        .single();
    return ExpenseModel.fromJson(data);
  }

  Future<void> deleteExpense(String id) async {
    await SupabaseService.client.from('expenses').delete().eq('id', id);
  }
}
