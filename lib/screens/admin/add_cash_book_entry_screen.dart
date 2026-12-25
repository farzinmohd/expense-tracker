import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../providers/data_providers.dart';
import '../../providers/settings_provider.dart';
import '../../services/supabase_service.dart';

class AddCashBookEntryScreen extends ConsumerStatefulWidget {
  final DateTime initialDate;

  const AddCashBookEntryScreen({super.key, required this.initialDate});

  @override
  ConsumerState<AddCashBookEntryScreen> createState() =>
      _AddCashBookEntryScreenState();
}

class _AddCashBookEntryScreenState extends ConsumerState<AddCashBookEntryScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  String _entryType = AppConstants.cashBookEntryTypes.first;
  late DateTime _date;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _date = AppDateUtils.dateOnly(widget.initialDate);
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final amount = double.parse(_amountCtrl.text.trim());
      await ref.read(cashBookServiceProvider).addEntry(
            entryDate: _date,
            entryType: _entryType,
            amount: amount,
            description: _descCtrl.text,
          );
      ref.read(dataRefreshProvider.notifier).bump();
      if (mounted) {
        showAppSnackBar(context, '$_entryType entry recorded.');
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, SupabaseService.friendlyError(e), isError: true);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = ref.watch(currencyProvider);
    final allowNegative = _entryType == 'Cash Adjustment';

    return Scaffold(
      appBar: AppBar(title: const Text('Add Cash Book Entry')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              DropdownButtonFormField<String>(
                initialValue: _entryType,
                decoration: const InputDecoration(
                  labelText: 'Entry Type *',
                  prefixIcon: Icon(Icons.account_balance_outlined),
                ),
                items: AppConstants.cashBookEntryTypes
                    .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _entryType = v);
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _amountCtrl,
                keyboardType: TextInputType.numberWithOptions(
                  decimal: true,
                  signed: allowNegative,
                ),
                decoration: InputDecoration(
                  labelText: 'Amount (${currency.code}) *',
                  prefixText: '${currency.symbol} ',
                  prefixIcon: const Icon(Icons.payments_outlined),
                  helperText: allowNegative
                      ? 'Use positive for cash added or negative (-) for cash reduction.'
                      : 'Must be greater than 0.',
                ),
                validator: (v) {
                  final val = double.tryParse((v ?? '').trim());
                  if (val == null || val == 0) return 'Enter a valid non-zero amount';
                  if (!allowNegative && val < 0) return 'Amount must be positive';
                  return null;
                },
              ),
              const SizedBox(height: 14),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () async {
                  final p = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now().add(const Duration(days: 30)),
                  );
                  if (p != null) setState(() => _date = AppDateUtils.dateOnly(p));
                },
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Date *',
                    prefixIcon: Icon(Icons.calendar_today_outlined),
                  ),
                  child: Text(AppDateUtils.formatMedium(_date)),
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  hintText: 'Add receipt reference or note...',
                  alignLabelWithHint: true,
                  prefixIcon: Icon(Icons.notes_outlined),
                ),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Save Entry'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
