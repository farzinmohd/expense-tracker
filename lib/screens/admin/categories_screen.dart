import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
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
          title: Text(existing == null ? 'New Category' : 'Edit Category'),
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
                    hintText: 'e.g., Food, Petrol, Rent',
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Icon',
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
                              : AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          entry.value,
                          size: 19,
                          color: selected
                              ? Colors.white
                              : Theme.of(ctx).colorScheme.primary,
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
                    subtitle: const Text('Archived categories remain in history'),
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
              style: FilledButton.styleFrom(minimumSize: const Size(0, 42)),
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
                    'Used in ${usage.expenseCount} expense(s) and ${usage.recurringCount} recurring schedule(s). Archive it or reassign its records first.',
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
                      minimumSize: const Size(0, 42),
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
      appBar: AppBar(title: const Text('Categories')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add_category_fab',
        onPressed: () => _showAddEditDialog(),
        icon: const Icon(Icons.add),
        label: const Text('Add Category'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: TextField(
              controller: _searchCtrl,
              decoration: const InputDecoration(
                hintText: 'Search categories...',
                prefixIcon: Icon(Icons.search_rounded, size: 20),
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
                    message: 'Add categories to organize company expenses.',
                  );
                }

                return ListView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 96),
                  children: [
                    SurfaceGroup(
                      children: [
                        for (final c in filtered)
                          ListTile(
                            leading: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: c.isActive
                                    ? theme.colorScheme.primaryContainer
                                    : AppColors.lightSurfaceSubtle,
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: Icon(
                                AppConstants.iconForCategory(c.iconName),
                                size: 19,
                                color: c.isActive
                                    ? theme.colorScheme.primary
                                    : AppColors.lightMuted,
                              ),
                            ),
                            title: Text(
                              c.name,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: c.isActive ? null : AppColors.lightMuted,
                              ),
                            ),
                            subtitle: c.isActive ? null : const Text('Archived'),
                            trailing: PopupMenuButton<String>(
                              icon: const Icon(Icons.more_horiz_rounded, size: 20),
                              onSelected: (v) {
                                if (v == 'edit') _showAddEditDialog(existing: c);
                                if (v == 'delete') _handleDelete(c, all);
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(value: 'edit', child: Text('Edit')),
                                PopupMenuItem(value: 'delete', child: Text('Delete')),
                              ],
                            ),
                            onTap: () => _showAddEditDialog(existing: c),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
