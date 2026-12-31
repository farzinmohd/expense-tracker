import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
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
        showAppSnackBar(context, '$_entryType recorded.');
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
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Add Cash Entry')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: [
              // Clean hero amount input
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
                  child: Column(
                    children: [
                      Text(
                        'AMOUNT (${currency.code})',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _amountCtrl,
                        textAlign: TextAlign.center,
                        autofocus: true,
                        keyboardType: TextInputType.numberWithOptions(
                          decimal: true,
                          signed: allowNegative,
                        ),
                        style: theme.textTheme.displaySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.primary,
                          fontFeatures: AppTheme.tabularFigures,
                        ),
                        decoration: InputDecoration(
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          errorBorder: InputBorder.none,
                          hintText: '${currency.symbol} 0.00',
                          prefixText: '${currency.symbol} ',
                          contentPadding: EdgeInsets.zero,
                        ),
                        validator: (v) {
                          final val = double.tryParse((v ?? '').trim());
                          if (val == null || val == 0) {
                            return 'Enter a non-zero amount';
                          }
                          if (!allowNegative && val < 0) return 'Must be positive';
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: _entryType,
                        decoration: const InputDecoration(
                          labelText: 'Entry Type',
                          prefixIcon: Icon(Icons.account_balance_outlined, size: 20),
                        ),
                        items: AppConstants.cashBookEntryTypes
                            .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _entryType = v);
                        },
                      ),
                      const SizedBox(height: 14),
                      InkWell(
                        borderRadius: BorderRadius.circular(14),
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
                            labelText: 'Date',
                            prefixIcon: Icon(Icons.calendar_today_outlined, size: 19),
                          ),
                          child: Text(AppDateUtils.formatMedium(_date)),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _descCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Description (Optional)',
                          hintText: 'Receipt reference or note...',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (allowNegative) ...[
                const SizedBox(height: 8),
                Text(
                  'Use a positive number to add cash or a minus sign (-) to reduce cash.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 28),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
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
