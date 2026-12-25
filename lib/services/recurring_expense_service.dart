import '../core/utils/date_utils.dart';
import '../models/recurring_expense_model.dart';
import 'supabase_service.dart';

class RecurringExpenseService {
  static const String _selectWithCategory = '*, categories(id, name)';

  Future<List<RecurringExpenseModel>> fetchAll() async {
    final data = await SupabaseService.client
        .from('recurring_expenses')
        .select(_selectWithCategory)
        .order('status')
        .order('next_due_date');
    return (data as List)
        .map((e) => RecurringExpenseModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> create({
    required String title,
    required double amount,
    required String categoryId,
    required String paymentMethod,
    required String frequency,
    required DateTime startDate,
    DateTime? endDate,
    String? description,
  }) async {
    final uid = SupabaseService.client.auth.currentUser?.id;
    final isoStart = AppDateUtils.toIsoDate(startDate);
    await SupabaseService.client.from('recurring_expenses').insert({
      'title': title.trim(),
      'amount': double.parse(amount.toStringAsFixed(2)),
      'category_id': categoryId,
      'payment_method': paymentMethod,
      'frequency': frequency,
      'start_date': isoStart,
      'end_date': endDate == null ? null : AppDateUtils.toIsoDate(endDate),
      'next_due_date': isoStart,
      'description': (description?.trim().isEmpty ?? true)
          ? null
          : description!.trim(),
      'status': 'active',
      'created_by': uid,
      'created_by_name_snapshot': 'Admin',
    });
  }

  Future<void> update({
    required String id,
    required String title,
    required double amount,
    required String categoryId,
    required String paymentMethod,
    required String frequency,
    required DateTime startDate,
    DateTime? endDate,
    required DateTime nextDueDate,
    String? description,
  }) async {
    await SupabaseService.client.from('recurring_expenses').update({
      'title': title.trim(),
      'amount': double.parse(amount.toStringAsFixed(2)),
      'category_id': categoryId,
      'payment_method': paymentMethod,
      'frequency': frequency,
      'start_date': AppDateUtils.toIsoDate(startDate),
      'end_date': endDate == null ? null : AppDateUtils.toIsoDate(endDate),
      'next_due_date': AppDateUtils.toIsoDate(nextDueDate),
      'description': (description?.trim().isEmpty ?? true)
          ? null
          : description!.trim(),
    }).eq('id', id);
  }

  Future<void> setStatus(String id, String status) async {
    await SupabaseService.client
        .from('recurring_expenses')
        .update({'status': status})
        .eq('id', id);
  }

  Future<void> delete(String id) async {
    await SupabaseService.client
        .from('recurring_expenses')
        .delete()
        .eq('id', id);
  }

  /// Safely triggers duplicate-free recurring expense generation on the database.
  Future<int> generateDueExpenses({DateTime? asOf}) async {
    final targetDate = AppDateUtils.toIsoDate(asOf ?? DateTime.now());
    final res = await SupabaseService.client.rpc(
      'generate_due_recurring_expenses',
      params: {'p_as_of': targetDate},
    );
    return (res as num?)?.toInt() ?? 0;
  }
}
