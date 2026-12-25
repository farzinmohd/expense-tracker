import '../core/utils/date_utils.dart';

class RecurringExpenseModel {
  final String id;
  final String title;
  final double amount;
  final String categoryId;
  final String categoryName;
  final String paymentMethod;
  final String? description;
  final String frequency; // daily, weekly, monthly, yearly
  final DateTime startDate;
  final DateTime? endDate;
  final DateTime nextDueDate;
  final String status; // active, paused, stopped
  final String createdByNameSnapshot;
  final DateTime createdAt;

  const RecurringExpenseModel({
    required this.id,
    required this.title,
    required this.amount,
    required this.categoryId,
    required this.categoryName,
    required this.paymentMethod,
    this.description,
    required this.frequency,
    required this.startDate,
    this.endDate,
    required this.nextDueDate,
    required this.status,
    required this.createdByNameSnapshot,
    required this.createdAt,
  });

  bool get isActive => status == 'active';
  bool get isPaused => status == 'paused';
  bool get isStopped => status == 'stopped';

  String get frequencyLabel {
    switch (frequency) {
      case 'daily':
        return 'Daily';
      case 'weekly':
        return 'Weekly';
      case 'monthly':
        return 'Monthly';
      case 'yearly':
        return 'Yearly';
      default:
        return frequency;
    }
  }

  factory RecurringExpenseModel.fromJson(Map<String, dynamic> json) {
    final categoryObj = json['categories'];
    String catName = (json['category_name'] as String?) ?? 'Uncategorized';
    if (categoryObj is Map<String, dynamic>) {
      catName = (categoryObj['name'] as String?) ?? catName;
    }

    return RecurringExpenseModel(
      id: json['id'] as String,
      title: (json['title'] as String?) ?? '',
      amount: (json['amount'] is num)
          ? (json['amount'] as num).toDouble()
          : (double.tryParse(json['amount']?.toString() ?? '') ?? 0.0),
      categoryId: json['category_id'] as String,
      categoryName: catName,
      paymentMethod: (json['payment_method'] as String?) ?? 'Bank Transfer',
      description: json['description'] as String?,
      frequency: (json['frequency'] as String?) ?? 'monthly',
      startDate: AppDateUtils.parseDate(json['start_date']?.toString() ?? ''),
      endDate: json['end_date'] == null
          ? null
          : AppDateUtils.parseDate(json['end_date'].toString()),
      nextDueDate: AppDateUtils.parseDate(json['next_due_date']?.toString() ?? ''),
      status: (json['status'] as String?) ?? 'active',
      createdByNameSnapshot: (json['created_by_name_snapshot'] as String?) ?? 'Admin',
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ?? DateTime.now(),
    );
  }
}
