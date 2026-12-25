class CategoryModel {
  final String id;
  final String name;
  final String iconName;
  final bool isActive;
  final int sortOrder;
  final DateTime createdAt;

  const CategoryModel({
    required this.id,
    required this.name,
    this.iconName = 'receipt_long',
    this.isActive = true,
    this.sortOrder = 0,
    required this.createdAt,
  });

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    return CategoryModel(
      id: json['id'] as String,
      name: (json['name'] as String?) ?? 'Unnamed',
      iconName: (json['icon_name'] as String?) ?? 'receipt_long',
      isActive: (json['is_active'] as bool?) ?? true,
      sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ?? DateTime.now(),
    );
  }
}

class CategoryUsage {
  final int expenseCount;
  final int recurringCount;
  final bool canDelete;

  const CategoryUsage({
    required this.expenseCount,
    required this.recurringCount,
    required this.canDelete,
  });

  factory CategoryUsage.fromJson(Map<String, dynamic> json) {
    return CategoryUsage(
      expenseCount: (json['expense_count'] as num?)?.toInt() ?? 0,
      recurringCount: (json['recurring_count'] as num?)?.toInt() ?? 0,
      canDelete: (json['can_delete'] as bool?) ?? false,
    );
  }
}
