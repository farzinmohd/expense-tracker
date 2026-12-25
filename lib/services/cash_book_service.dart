import '../core/utils/date_utils.dart';
import '../models/cash_book_models.dart';
import 'supabase_service.dart';

class CashBookService {
  Future<DailyCashBookStatement> getDailyStatement(DateTime date) async {
    final data = await SupabaseService.client.rpc(
      'get_daily_cash_book',
      params: {'p_date': AppDateUtils.toIsoDate(date)},
    );
    return DailyCashBookStatement.fromJson(
      Map<String, dynamic>.from(data as Map),
    );
  }

  Future<List<CashBookHistoryItem>> getHistory({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final data = await SupabaseService.client.rpc(
      'get_cash_book_history',
      params: {
        'p_start': AppDateUtils.toIsoDate(startDate),
        'p_end': AppDateUtils.toIsoDate(endDate),
      },
    );
    return (data as List? ?? [])
        .map((e) => CashBookHistoryItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<List<CashBookEntry>> fetchEntriesForRange({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final data = await SupabaseService.client
        .from('cash_book_entries')
        .select()
        .gte('entry_date', AppDateUtils.toIsoDate(startDate))
        .lte('entry_date', AppDateUtils.toIsoDate(endDate))
        .order('entry_date', ascending: false)
        .order('created_at', ascending: false);
    return (data as List)
        .map((e) => CashBookEntry.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<CashBookEntry> addEntry({
    required DateTime entryDate,
    required String entryType,
    required double amount,
    String? description,
  }) async {
    final uid = SupabaseService.client.auth.currentUser?.id;
    final data = await SupabaseService.client
        .from('cash_book_entries')
        .insert({
          'entry_date': AppDateUtils.toIsoDate(entryDate),
          'entry_type': entryType,
          'amount': double.parse(amount.toStringAsFixed(2)),
          'description': (description?.trim().isEmpty ?? true)
              ? null
              : description!.trim(),
          'created_by': uid,
          'created_by_name_snapshot': 'Admin',
        })
        .select()
        .single();
    return CashBookEntry.fromJson(data);
  }

  Future<void> deleteEntry(String entryId) async {
    await SupabaseService.client
        .from('cash_book_entries')
        .delete()
        .eq('id', entryId);
  }

  Future<DailyCashBookStatement> setOpeningBalance({
    required DateTime date,
    required double amount,
    required String reason,
  }) async {
    final data = await SupabaseService.client.rpc(
      'set_daily_opening_balance',
      params: {
        'p_date': AppDateUtils.toIsoDate(date),
        'p_opening_balance': double.parse(amount.toStringAsFixed(2)),
        'p_reason': reason.trim(),
      },
    );
    return DailyCashBookStatement.fromJson(
      Map<String, dynamic>.from(data as Map),
    );
  }

  Future<List<OpeningBalanceAuditEntry>> fetchOpeningBalanceAudit(DateTime date) async {
    final data = await SupabaseService.client
        .from('cash_book_opening_balance_audit')
        .select()
        .eq('balance_date', AppDateUtils.toIsoDate(date))
        .order('changed_at', ascending: false);
    return (data as List)
        .map((e) => OpeningBalanceAuditEntry.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
