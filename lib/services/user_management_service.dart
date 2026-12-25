import '../models/user_profile.dart';
import 'supabase_service.dart';

class UserManagementService {
  Future<List<UserProfile>> fetchAllProfiles({bool includeDeleted = false}) async {
    var query = SupabaseService.client.from('profiles').select();
    if (!includeDeleted) {
      query = query.eq('is_deleted', false);
    }
    final data = await query.order('role').order('full_name');
    return (data as List)
        .map((row) => UserProfile.fromJson(row as Map<String, dynamic>))
        .toList();
  }

  /// Edge Function slug deployed on Supabase (defaults to 'hyper-handler',
  /// overridable via `--dart-define=MANAGE_USER_FUNCTION=admin-manage-user`).
  static const String _functionName = String.fromEnvironment(
    'MANAGE_USER_FUNCTION',
    defaultValue: 'hyper-handler',
  );

  Future<Map<String, dynamic>> _invoke(Map<String, dynamic> body) async {
    final res = await SupabaseService.client.functions.invoke(
      _functionName,
      body: body,
    );
    final data = res.data;
    if (res.status >= 400) {
      final err = data is Map ? (data['error'] ?? 'Operation failed') : 'Operation failed';
      throw Exception(err.toString());
    }
    if (data is Map && data['error'] != null) {
      throw Exception(data['error'].toString());
    }
    return data is Map<String, dynamic> ? data : {};
  }

  Future<void> createEmployee({
    required String fullName,
    required String email,
    required String temporaryPassword,
    String? phone,
    String? jobTitle,
  }) async {
    await _invoke({
      'action': 'create',
      'full_name': fullName.trim(),
      'email': email.trim().toLowerCase(),
      'password': temporaryPassword,
      'phone': phone?.trim(),
      'job_title': jobTitle?.trim(),
    });
  }

  Future<void> updateEmployee({
    required String userId,
    required String fullName,
    required String email,
    String? phone,
    String? jobTitle,
  }) async {
    await _invoke({
      'action': 'update',
      'user_id': userId,
      'full_name': fullName.trim(),
      'email': email.trim().toLowerCase(),
      'phone': phone?.trim(),
      'job_title': jobTitle?.trim(),
    });
  }

  Future<void> deactivateEmployee(String userId) async {
    await _invoke({'action': 'deactivate', 'user_id': userId});
  }

  Future<void> reactivateEmployee(String userId) async {
    await _invoke({'action': 'reactivate', 'user_id': userId});
  }

  Future<void> resetEmployeePassword({
    required String userId,
    required String newPassword,
  }) async {
    await _invoke({
      'action': 'reset_password',
      'user_id': userId,
      'password': newPassword,
    });
  }

  /// Soft-deletes employee, disables login, and preserves all historical expenses.
  Future<void> softDeleteEmployee(String userId) async {
    await _invoke({'action': 'soft_delete', 'user_id': userId});
  }
}
