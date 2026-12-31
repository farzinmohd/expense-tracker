import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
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
      showAppSnackBar(context, 'Please select a category.', isError: true);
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

      ref.read(dataRefreshProvider.notifier).bump();

      if (mounted) {
        showAppSnackBar(
          context,
          _isEdit ? 'Expense updated.' : 'Expense saved.',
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
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit Expense' : 'New Expense'),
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
              title: 'No categories yet',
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
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                children: [
                  // Hero Amount Input (Wise / GPay minimal fintech style)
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
                            autofocus: !_isEdit,
                            keyboardType:
                                const TextInputType.numberWithOptions(decimal: true),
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
                              prefixStyle: theme.textTheme.headlineMedium?.copyWith(
                                color: theme.colorScheme.primary.withValues(alpha: 0.6),
                                fontWeight: FontWeight.w600,
                              ),
                              contentPadding: EdgeInsets.zero,
                            ),
                            validator: (v) {
                              final parsed = double.tryParse((v ?? '').trim());
                              if (parsed == null || parsed <= 0) {
                                return 'Enter an amount greater than 0';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Details card
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextFormField(
                            controller: _titleCtrl,
                            textCapitalization: TextCapitalization.sentences,
                            decoration: const InputDecoration(
                              labelText: 'What was this for?',
                              hintText: 'e.g., Lunch, Fuel, Office supplies',
                              prefixIcon: Icon(Icons.edit_outlined, size: 20),
                            ),
                            validator: (v) =>
                                (v == null || v.trim().isEmpty) ? 'Enter a title' : null,
                          ),
                          const SizedBox(height: 14),
                          DropdownButtonFormField<String>(
                            initialValue: categories.any((c) => c.id == _selectedCategoryId)
                                ? _selectedCategoryId
                                : null,
                            decoration: const InputDecoration(
                              labelText: 'Category',
                              prefixIcon: Icon(Icons.grid_view_outlined, size: 20),
                            ),
                            items: categories
                                .map(
                                  (c) => DropdownMenuItem(
                                    value: c.id,
                                    child: Text(c.name),
                                  ),
                                )
                                .toList(),
                            onChanged: (val) => setState(() => _selectedCategoryId = val),
                            validator: (v) => v == null ? 'Select a category' : null,
                          ),
                          const SizedBox(height: 14),
                          InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: _pickDate,
                            child: InputDecorator(
                              decoration: const InputDecoration(
                                labelText: 'Date',
                                prefixIcon: Icon(Icons.calendar_today_outlined, size: 19),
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
                                    labelText: 'Paid By',
                                    prefixIcon: Icon(Icons.person_outline, size: 20),
                                  ),
                                  items: active
                                      .map(
                                        (p) => DropdownMenuItem(
                                          value: p.id,
                                          child: Text(p.fullName),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (v) => setState(() => _selectedEmployeeId = v),
                                );
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Payment Method pills
                  Text(
                    'Payment Method',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final method in AppConstants.paymentMethods)
                        ChoiceChip(
                          label: Text(method),
                          selected: _selectedPaymentMethod == method,
                          labelStyle: TextStyle(
                            color: _selectedPaymentMethod == method
                                ? Colors.white
                                : theme.colorScheme.onSurface,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                          showCheckmark: false,
                          onSelected: (_) =>
                              setState(() => _selectedPaymentMethod = method),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _selectedPaymentMethod == 'Cash'
                        ? 'Deducted from physical Daily Cash Book balance.'
                        : 'Tracked in total expenses; does not reduce physical cash.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),

                  TextFormField(
                    controller: _descCtrl,
                    maxLines: 2,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Notes (Optional)',
                      hintText: 'Bill number, vendor, or context...',
                    ),
                  ),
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
                        : Text(_isEdit ? 'Save Changes' : 'Save Expense'),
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
