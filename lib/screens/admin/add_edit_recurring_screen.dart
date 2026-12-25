import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/recurring_expense_model.dart';
import '../../providers/data_providers.dart';
import '../../providers/settings_provider.dart';
import '../../services/supabase_service.dart';

class AddEditRecurringScreen extends ConsumerStatefulWidget {
  final RecurringExpenseModel? existing;

  const AddEditRecurringScreen({super.key, this.existing});

  @override
  ConsumerState<AddEditRecurringScreen> createState() =>
      _AddEditRecurringScreenState();
}

class _AddEditRecurringScreenState extends ConsumerState<AddEditRecurringScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  String? _categoryId;
  String _paymentMethod = 'Bank Transfer';
  String _frequency = 'monthly';
  DateTime _startDate = AppDateUtils.dateOnly(DateTime.now());
  DateTime? _endDate;
  DateTime _nextDueDate = AppDateUtils.dateOnly(DateTime.now());
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _titleCtrl.text = e.title;
      _amountCtrl.text = e.amount.toStringAsFixed(2);
      _descCtrl.text = e.description ?? '';
      _categoryId = e.categoryId;
      _paymentMethod = e.paymentMethod;
      _frequency = e.frequency;
      _startDate = e.startDate;
      _endDate = e.endDate;
      _nextDueDate = e.nextDueDate;
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _categoryId == null) return;
    setState(() => _saving = true);
    try {
      final svc = ref.read(recurringExpenseServiceProvider);
      final amount = double.parse(_amountCtrl.text.trim());
      if (_isEdit) {
        await svc.update(
          id: widget.existing!.id,
          title: _titleCtrl.text,
          amount: amount,
          categoryId: _categoryId!,
          paymentMethod: _paymentMethod,
          frequency: _frequency,
          startDate: _startDate,
          endDate: _endDate,
          nextDueDate: _nextDueDate,
          description: _descCtrl.text,
        );
      } else {
        await svc.create(
          title: _titleCtrl.text,
          amount: amount,
          categoryId: _categoryId!,
          paymentMethod: _paymentMethod,
          frequency: _frequency,
          startDate: _startDate,
          endDate: _endDate,
          description: _descCtrl.text,
        );
      }
      ref.read(dataRefreshProvider.notifier).bump();
      if (mounted) {
        showAppSnackBar(
          context,
          _isEdit ? 'Recurring schedule updated.' : 'Recurring schedule created.',
        );
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) showAppSnackBar(context, SupabaseService.friendlyError(e), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(activeCategoriesProvider).value ?? [];
    final currency = ref.watch(currencyProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit Recurring Expense' : 'Add Recurring Expense'),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextFormField(
                controller: _titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Title *',
                  hintText: 'e.g., Office Rent, Internet Bill',
                  prefixIcon: Icon(Icons.title_outlined),
                ),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter title' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Amount (${currency.code}) *',
                  prefixText: '${currency.symbol} ',
                  prefixIcon: const Icon(Icons.payments_outlined),
                ),
                validator: (v) {
                  final p = double.tryParse((v ?? '').trim());
                  if (p == null || p <= 0) return 'Enter a valid amount';
                  return null;
                },
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: categories.any((c) => c.id == _categoryId)
                    ? _categoryId
                    : null,
                decoration: const InputDecoration(
                  labelText: 'Category *',
                  prefixIcon: Icon(Icons.category_outlined),
                ),
                items: categories
                    .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
                    .toList(),
                onChanged: (v) => setState(() => _categoryId = v),
                validator: (v) => v == null ? 'Select category' : null,
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _paymentMethod,
                decoration: const InputDecoration(
                  labelText: 'Payment Method *',
                  prefixIcon: Icon(Icons.account_balance_wallet_outlined),
                ),
                items: AppConstants.paymentMethods
                    .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _paymentMethod = v);
                },
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _frequency,
                decoration: const InputDecoration(
                  labelText: 'Frequency *',
                  prefixIcon: Icon(Icons.repeat),
                ),
                items: AppConstants.recurringFrequencies
                    .map((f) => DropdownMenuItem(
                          value: f,
                          child: Text(AppConstants.frequencyLabel(f)),
                        ))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _frequency = v);
                },
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.calendar_today_outlined, size: 18),
                      label: Text('Start: ${AppDateUtils.formatMedium(_startDate)}'),
                      onPressed: () async {
                        final p = await showDatePicker(
                          context: context,
                          initialDate: _startDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2035),
                        );
                        if (p != null) {
                          setState(() {
                            _startDate = AppDateUtils.dateOnly(p);
                            if (!_isEdit) _nextDueDate = _startDate;
                          });
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.event_outlined, size: 18),
                      label: Text(
                        _endDate == null
                            ? 'Optional End Date (Never)'
                            : 'End: ${AppDateUtils.formatMedium(_endDate!)}',
                      ),
                      onPressed: () async {
                        final p = await showDatePicker(
                          context: context,
                          initialDate: _endDate ?? _startDate.add(const Duration(days: 30)),
                          firstDate: _startDate,
                          lastDate: DateTime(2040),
                        );
                        if (p != null) setState(() => _endDate = AppDateUtils.dateOnly(p));
                      },
                    ),
                  ),
                  if (_endDate != null)
                    IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () => setState(() => _endDate = null),
                    ),
                ],
              ),
              if (_isEdit) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  icon: const Icon(Icons.update, size: 18),
                  label: Text('Next Due: ${AppDateUtils.formatMedium(_nextDueDate)}'),
                  onPressed: () async {
                    final p = await showDatePicker(
                      context: context,
                      initialDate: _nextDueDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2040),
                    );
                    if (p != null) setState(() => _nextDueDate = AppDateUtils.dateOnly(p));
                  },
                ),
              ],
              const SizedBox(height: 14),
              TextFormField(
                controller: _descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Description (Optional)',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Text(_isEdit ? 'Update Schedule' : 'Create Schedule'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
