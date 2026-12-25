import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/date_utils.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/expense_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/data_providers.dart';
import '../../providers/settings_provider.dart';
import '../../services/supabase_service.dart';

class AddEditExpenseScreen extends ConsumerStatefulWidget {
  final ExpenseModel? existing;
  final bool isAdminMode;

  const AddEditExpenseScreen({
    super.key,
    this.existing,
    this.isAdminMode = false,
  });

  @override
  ConsumerState<AddEditExpenseScreen> createState() => _AddEditExpenseScreenState();
}

class _AddEditExpenseScreenState extends ConsumerState<AddEditExpenseScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _descCtrl = TextEditingController();

  String? _selectedCategoryId;
  String _selectedPaymentMethod = AppConstants.paymentMethods.first;
  DateTime _selectedDate = AppDateUtils.dateOnly(DateTime.now());
  String? _selectedEmployeeId;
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
      _selectedCategoryId = e.categoryId;
      _selectedPaymentMethod = e.paymentMethod;
      _selectedDate = e.expenseDate;
      _selectedEmployeeId = e.createdBy;
    } else {
      _selectedEmployeeId = ref.read(authControllerProvider).profile?.id;
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (picked != null) {
      setState(() => _selectedDate = AppDateUtils.dateOnly(picked));
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedCategoryId == null) {
      showAppSnackBar(context, 'Please select an expense category.', isError: true);
      return;
    }

    setState(() => _saving = true);
    try {
      final service = ref.read(expenseServiceProvider);
      final amount = double.parse(_amountCtrl.text.trim());

      if (_isEdit) {
        await service.updateExpense(
          id: widget.existing!.id,
          title: _titleCtrl.text,
          amount: amount,
          categoryId: _selectedCategoryId!,
          expenseDate: _selectedDate,
          paymentMethod: _selectedPaymentMethod,
          description: _descCtrl.text,
        );
      } else {
        await service.createExpense(
          title: _titleCtrl.text,
          amount: amount,
          categoryId: _selectedCategoryId!,
          expenseDate: _selectedDate,
          paymentMethod: _selectedPaymentMethod,
          description: _descCtrl.text,
          createdByUserId: widget.isAdminMode ? _selectedEmployeeId : null,
        );
      }

      // Immediately update dashboards, history, reports & Daily Cash Book.
      ref.read(dataRefreshProvider.notifier).bump();

      if (mounted) {
        showAppSnackBar(
          context,
          _isEdit ? 'Expense updated.' : 'Expense saved successfully.',
        );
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
    final categoriesAsync = ref.watch(activeCategoriesProvider);
    final currency = ref.watch(currencyProvider);
    final profilesAsync = widget.isAdminMode ? ref.watch(allProfilesProvider) : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit Expense' : 'Add Expense'),
      ),
      body: categoriesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => ErrorStateView(
          message: SupabaseService.friendlyError(err),
          onRetry: () => ref.invalidate(activeCategoriesProvider),
        ),
        data: (categories) {
          if (categories.isEmpty) {
            return const EmptyStateView(
              icon: Icons.category_outlined,
              title: 'No categories available',
              message: 'Ask your administrator to add expense categories first.',
            );
          }

          if (_selectedCategoryId != null &&
              !categories.any((c) => c.id == _selectedCategoryId)) {
            if (!_isEdit) _selectedCategoryId = null;
          }

          return SafeArea(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  TextFormField(
                    controller: _titleCtrl,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Expense Title *',
                      hintText: 'e.g., Team Lunch, Office Supplies',
                      prefixIcon: Icon(Icons.title_outlined),
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Enter expense title' : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _amountCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'Amount (${currency.code}) *',
                      prefixIcon: const Icon(Icons.payments_outlined),
                      prefixText: '${currency.symbol} ',
                    ),
                    validator: (v) {
                      final parsed = double.tryParse((v ?? '').trim());
                      if (parsed == null || parsed <= 0) {
                        return 'Enter a valid amount greater than 0';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    initialValue: categories.any((c) => c.id == _selectedCategoryId)
                        ? _selectedCategoryId
                        : null,
                    decoration: const InputDecoration(
                      labelText: 'Expense Category *',
                      prefixIcon: Icon(Icons.category_outlined),
                    ),
                    items: categories
                        .map(
                          (c) => DropdownMenuItem(
                            value: c.id,
                            child: Row(
                              children: [
                                Icon(AppConstants.iconForCategory(c.iconName), size: 18),
                                const SizedBox(width: 8),
                                Text(c.name),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) => setState(() => _selectedCategoryId = val),
                    validator: (v) => v == null ? 'Select a category' : null,
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    initialValue: _selectedPaymentMethod,
                    decoration: const InputDecoration(
                      labelText: 'Payment Method *',
                      prefixIcon: Icon(Icons.account_balance_wallet_outlined),
                    ),
                    items: AppConstants.paymentMethods
                        .map(
                          (m) => DropdownMenuItem(
                            value: m,
                            child: Row(
                              children: [
                                Icon(AppConstants.iconForPaymentMethod(m), size: 18),
                                const SizedBox(width: 8),
                                Text(m),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedPaymentMethod = val);
                    },
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _selectedPaymentMethod == 'Cash'
                        ? 'Cash expense: reduces physical Daily Cash Book balance.'
                        : 'Non-cash expense: tracked in total expenses without reducing physical cash.',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: _selectedPaymentMethod == 'Cash'
                              ? const Color(0xFF0F766E)
                              : Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 14),
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _pickDate,
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Expense Date *',
                        prefixIcon: Icon(Icons.calendar_today_outlined),
                        suffixIcon: Icon(Icons.edit_calendar_outlined),
                      ),
                      child: Text(AppDateUtils.formatMedium(_selectedDate)),
                    ),
                  ),
                  if (widget.isAdminMode && !_isEdit && profilesAsync != null) ...[
                    const SizedBox(height: 14),
                    profilesAsync.when(
                      loading: () => const SizedBox.shrink(),
                      error: (_, _) => const SizedBox.shrink(),
                      data: (profiles) {
                        final active = profiles.where((p) => p.isActive).toList();
                        if (active.isEmpty) return const SizedBox.shrink();
                        return DropdownButtonFormField<String>(
                          initialValue: active.any((p) => p.id == _selectedEmployeeId)
                              ? _selectedEmployeeId
                              : active.first.id,
                          decoration: const InputDecoration(
                            labelText: 'Recorded For (Employee / Admin)',
                            prefixIcon: Icon(Icons.person_outline),
                          ),
                          items: active
                              .map(
                                (p) => DropdownMenuItem(
                                  value: p.id,
                                  child: Text('${p.fullName} (${p.role == 'admin' ? 'Admin' : 'Employee'})'),
                                ),
                              )
                              .toList(),
                          onChanged: (v) => setState(() => _selectedEmployeeId = v),
                        );
                      },
                    ),
                  ],
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _descCtrl,
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Description (Optional)',
                      hintText: 'Add bill number, vendor, or notes...',
                      alignLabelWithHint: true,
                      prefixIcon: Icon(Icons.notes_outlined),
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.check),
                    label: Text(_isEdit ? 'Update Expense' : 'Save Expense'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
