import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/category_model.dart';
import '../../providers/data_providers.dart';
import '../../services/supabase_service.dart';

class CategoriesScreen extends ConsumerStatefulWidget {
  const CategoriesScreen({super.key});

  @override
  ConsumerState<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends ConsumerState<CategoriesScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _showAddEditDialog({CategoryModel? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    String selectedIcon = existing?.iconName ?? 'receipt_long';
    bool isActive = existing?.isActive ?? true;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(existing == null ? 'Add Category' : 'Edit Category'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Category Name *',
                    hintText: 'e.g., Food, Petrol, Office Rent',
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Choose Icon',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: AppConstants.categoryIcons.entries.map((entry) {
                    final selected = selectedIcon == entry.key;
                    return InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => setDlg(() => selectedIcon = entry.key),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: selected
                              ? Theme.of(ctx).colorScheme.primary
                              : Theme.of(ctx).colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          entry.value,
                          size: 20,
                          color: selected
                              ? Colors.white
                              : Theme.of(ctx).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    );
                  }).toList(),
                ),
                if (existing != null) ...[
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Active'),
                    subtitle: const Text('Archived categories stay in history'),
                    value: isActive,
                    onChanged: (v) => setDlg(() => isActive = v),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(existing == null ? 'Add' : 'Save'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && nameCtrl.text.trim().isNotEmpty) {
      try {
        final svc = ref.read(categoryServiceProvider);
        if (existing == null) {
          await svc.createCategory(name: nameCtrl.text, iconName: selectedIcon);
        } else {
          await svc.updateCategory(
            id: existing.id,
            name: nameCtrl.text,
            iconName: selectedIcon,
            isActive: isActive,
          );
        }
        ref.read(dataRefreshProvider.notifier).bump();
        if (mounted) {
          showAppSnackBar(
            context,
            existing == null ? 'Category added.' : 'Category updated.',
          );
        }
      } catch (e) {
        if (mounted) {
          showAppSnackBar(context, SupabaseService.friendlyError(e), isError: true);
        }
      }
    }
  }

  Future<void> _handleDelete(
    CategoryModel category,
    List<CategoryModel> allCategories,
  ) async {
    try {
      final svc = ref.read(categoryServiceProvider);
      final usage = await svc.getUsage(category.id);

      if (!mounted) return;
      if (usage.canDelete) {
        final ok = await showConfirmDialog(
          context,
          title: 'Delete "${category.name}"?',
          message: 'This category is unused and can be safely deleted.',
        );
        if (!ok) return;
        await svc.deleteCategory(category.id);
        ref.read(dataRefreshProvider.notifier).bump();
        if (mounted) showAppSnackBar(context, 'Category deleted.');
      } else {
        final targets = allCategories
            .where((c) => c.id != category.id && c.isActive)
            .toList();
        String? targetId = targets.isNotEmpty ? targets.first.id : null;

        final action = await showDialog<String>(
          context: context,
          builder: (ctx) => StatefulBuilder(
            builder: (ctx, setDlg) => AlertDialog(
              title: Text('"${category.name}" is in use'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Used in ${usage.expenseCount} expense(s) and ${usage.recurringCount} recurring schedule(s). You can archive it or reassign its records before deleting.',
                  ),
                  if (targets.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: targetId,
                      decoration: const InputDecoration(labelText: 'Reassign To'),
                      items: targets
                          .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
                          .toList(),
                      onChanged: (v) => setDlg(() => targetId = v),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                OutlinedButton(
                  onPressed: () => Navigator.of(ctx).pop('archive'),
                  child: const Text('Archive'),
                ),
                if (targets.isNotEmpty)
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Theme.of(ctx).colorScheme.error,
                      minimumSize: const Size(0, 40),
                    ),
                    onPressed: () => Navigator.of(ctx).pop('reassign'),
                    child: const Text('Reassign & Delete'),
                  ),
              ],
            ),
          ),
        );

        if (action == 'archive') {
          await svc.updateCategory(
            id: category.id,
            name: category.name,
            iconName: category.iconName,
            isActive: false,
          );
          ref.read(dataRefreshProvider.notifier).bump();
          if (mounted) showAppSnackBar(context, 'Category archived.');
        } else if (action == 'reassign' && targetId != null) {
          await svc.reassignAndDelete(
            oldCategoryId: category.id,
            newCategoryId: targetId!,
          );
          ref.read(dataRefreshProvider.notifier).bump();
          if (mounted) showAppSnackBar(context, 'Records reassigned and category deleted.');
        }
      }
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, SupabaseService.friendlyError(e), isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(allCategoriesProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Expense Categories')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add_category_fab',
        onPressed: () => _showAddEditDialog(),
        icon: const Icon(Icons.add),
        label: const Text('Add Category'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: TextField(
              controller: _searchCtrl,
              decoration: const InputDecoration(
                hintText: 'Search categories...',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
            ),
          ),
          Expanded(
            child: categoriesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => ErrorStateView(
                message: SupabaseService.friendlyError(err),
                onRetry: () => ref.read(dataRefreshProvider.notifier).bump(),
              ),
              data: (all) {
                final filtered = all
                    .where((c) => _query.isEmpty || c.name.toLowerCase().contains(_query))
                    .toList();

                if (filtered.isEmpty) {
                  return const EmptyStateView(
                    icon: Icons.category_outlined,
                    title: 'No categories found',
                    message: 'Add dynamic categories separate from payment methods.',
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                  itemCount: filtered.length,
                  itemBuilder: (ctx, i) {
                    final c = filtered[i];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Card(
                        child: ListTile(
                          leading: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: c.isActive
                                  ? theme.colorScheme.primary.withValues(alpha: 0.1)
                                  : Colors.grey.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              AppConstants.iconForCategory(c.iconName),
                              color: c.isActive ? theme.colorScheme.primary : Colors.grey,
                            ),
                          ),
                          title: Text(
                            c.name,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: c.isActive ? null : Colors.grey,
                            ),
                          ),
                          subtitle: Text(c.isActive ? 'Active' : 'Archived'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.edit_outlined),
                                onPressed: () => _showAddEditDialog(existing: c),
                              ),
                              IconButton(
                                icon: Icon(Icons.delete_outline,
                                    color: theme.colorScheme.error),
                                onPressed: () => _handleDelete(c, all),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
