import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseService {
  SupabaseService._();

  static SupabaseClient get client => Supabase.instance.client;

  static String friendlyError(Object error) {
    if (error is AuthException) {
      final msg = error.message.toLowerCase();
      if (msg.contains('invalid login credentials')) {
        return 'Invalid email or password. Please try again.';
      }
      if (msg.contains('banned') || msg.contains('user is banned')) {
        return 'Your account has been deactivated. Contact your administrator.';
      }
      if (msg.contains('email not confirmed')) {
        return 'Email not confirmed. Contact your administrator.';
      }
      return error.message;
    }
    if (error is FunctionException) {
      final details = error.details;
      if (details is Map && details['error'] != null) {
        return details['error'].toString();
      }
      return error.reasonPhrase ?? 'Server operation failed.';
    }
    if (error is PostgrestException) {
      if (error.code == '23505') {
        return 'A record with this value already exists.';
      }
      if (error.code == '23503') {
        return 'This record is linked to historical transactions and cannot be deleted.';
      }
      if (error.code == '42501') {
        return 'You do not have permission to perform this action.';
      }
      return error.message;
    }
    final text = error.toString();
    return text.replaceFirst(RegExp(r'^Exception:\s*'), '');
  }
}
