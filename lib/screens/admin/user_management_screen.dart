import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../providers/data_providers.dart';
import '../../services/supabase_service.dart';
import 'add_edit_user_screen.dart';
import 'employee_detail_screen.dart';

class UserManagementScreen extends ConsumerStatefulWidget {
  const UserManagementScreen({super.key});

  @override
  ConsumerState<UserManagementScreen> createState() => _UserManagementScreenState();
}

class _UserManagementScreenState extends ConsumerState<UserManagementScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profilesAsync = ref.watch(allProfilesProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Employees')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add_employee_fab',
        onPressed: () async {
          final created = await Navigator.of(context).push<bool>(
            MaterialPageRoute(builder: (_) => const AddEditUserScreen()),
          );
          if (created == true) {
            ref.read(dataRefreshProvider.notifier).bump();
          }
        },
        icon: const Icon(Icons.add),
        label: const Text('Add Employee'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Search employees...',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                      )
                    : null,
              ),
              onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
            ),
          ),
          Expanded(
            child: profilesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => ErrorStateView(
                message: SupabaseService.friendlyError(err),
                onRetry: () => ref.read(dataRefreshProvider.notifier).bump(),
              ),
              data: (profiles) {
                final filtered = profiles.where((p) {
                  if (_query.isEmpty) return true;
                  return p.fullName.toLowerCase().contains(_query) ||
                      p.email.toLowerCase().contains(_query) ||
                      (p.jobTitle?.toLowerCase().contains(_query) ?? false);
                }).toList();

                if (filtered.isEmpty) {
                  return const EmptyStateView(
                    icon: Icons.people_outline,
                    title: 'No employees found',
                    message: 'Tap "Add Employee" to invite a team member.',
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async => ref.read(dataRefreshProvider.notifier).bump(),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 96),
                    children: [
                      SurfaceGroup(
                        children: [
                          for (final p in filtered)
                            ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 6,
                              ),
                              leading: CircleAvatar(
                                backgroundColor: p.isActive
                                    ? theme.colorScheme.primaryContainer
                                    : AppColors.lightSurfaceSubtle,
                                child: Text(
                                  p.initials,
                                  style: TextStyle(
                                    color: p.isActive
                                        ? theme.colorScheme.primary
                                        : AppColors.lightMuted,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              title: Text(
                                p.fullName,
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                              subtitle: Text(
                                p.email,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              trailing: Text(
                                p.role == 'admin'
                                    ? 'Admin'
                                    : (p.isActive ? 'Active' : 'Inactive'),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: p.role == 'admin'
                                      ? theme.colorScheme.primary
                                      : (p.isActive
                                          ? AppColors.positive
                                          : AppColors.negative),
                                ),
                              ),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => EmployeeDetailScreen(profile: p),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
