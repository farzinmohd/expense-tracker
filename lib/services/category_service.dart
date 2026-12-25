import '../models/category_model.dart';
import 'supabase_service.dart';

class CategoryService {
  Future<List<CategoryModel>> fetchCategories({bool includeInactive = false}) async {
    var query = SupabaseService.client.from('categories').select();
    if (!includeInactive) {
      query = query.eq('is_active', true);
    }
    final data = await query.order('sort_order').order('name');
    return (data as List)
        .map((row) => CategoryModel.fromJson(row as Map<String, dynamic>))
        .toList();
  }

  Future<CategoryModel> createCategory({
    required String name,
    required String iconName,
  }) async {
    final userId = SupabaseService.client.auth.currentUser?.id;
    final data = await SupabaseService.client
        .from('categories')
        .insert({
          'name': name.trim(),
          'icon_name': iconName,
          'is_active': true,
          'created_by': userId,
        })
        .select()
        .single();
    return CategoryModel.fromJson(data);
  }

  Future<CategoryModel> updateCategory({
    required String id,
    required String name,
    required String iconName,
    required bool isActive,
  }) async {
    final data = await SupabaseService.client
        .from('categories')
        .update({
          'name': name.trim(),
          'icon_name': iconName,
          'is_active': isActive,
        })
        .eq('id', id)
        .select()
        .single();
    return CategoryModel.fromJson(data);
  }

  Future<CategoryUsage> getUsage(String categoryId) async {
    final data = await SupabaseService.client.rpc(
      'get_category_usage_count',
      params: {'p_category_id': categoryId},
    );
    return CategoryUsage.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<void> deleteCategory(String categoryId) async {
    await SupabaseService.client.from('categories').delete().eq('id', categoryId);
  }

  Future<void> reassignAndDelete({
    required String oldCategoryId,
    required String newCategoryId,
  }) async {
    await SupabaseService.client.rpc(
      'reassign_and_delete_category',
      params: {
        'p_old_category_id': oldCategoryId,
        'p_new_category_id': newCategoryId,
      },
    );
  }
}
