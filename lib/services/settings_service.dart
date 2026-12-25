import '../models/company_settings.dart';
import 'supabase_service.dart';

class SettingsService {
  Future<CompanySettings> fetchCompanySettings() async {
    final data = await SupabaseService.client
        .from('company_settings')
        .select()
        .eq('id', 1)
        .maybeSingle();
    if (data == null) return CompanySettings.defaults();
    return CompanySettings.fromJson(data);
  }

  Future<CompanySettings> updateCompanySettings(CompanySettings settings) async {
    final uid = SupabaseService.client.auth.currentUser?.id;
    final data = await SupabaseService.client
        .from('company_settings')
        .update({
          'company_name': settings.companyName.trim(),
          'company_address': settings.companyAddress.trim(),
          'company_phone': settings.companyPhone.trim(),
          'company_email': settings.companyEmail.trim(),
          'tax_number': settings.taxNumber.trim(),
          'default_currency': settings.defaultCurrency,
          'updated_by': uid,
        })
        .eq('id', 1)
        .select()
        .single();
    return CompanySettings.fromJson(data);
  }

  Future<void> updateUserProfile({
    required String userId,
    required String fullName,
    String? phone,
    String? preferredCurrency,
  }) async {
    final updates = <String, dynamic>{
      'full_name': fullName.trim(),
      'phone': (phone?.trim().isEmpty ?? true) ? null : phone!.trim(),
    };
    if (preferredCurrency != null) {
      updates['preferred_currency'] = preferredCurrency;
    }
    await SupabaseService.client
        .from('profiles')
        .update(updates)
        .eq('id', userId);
  }
}
