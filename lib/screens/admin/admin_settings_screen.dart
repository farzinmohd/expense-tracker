import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/currency_selector.dart';
import '../../models/company_settings.dart';
import '../../providers/auth_provider.dart';
import '../../providers/settings_provider.dart';
import '../../services/supabase_service.dart';
import '../shared/change_password_screen.dart';
import 'categories_screen.dart';
import 'recurring_expenses_screen.dart';

class AdminSettingsScreen extends ConsumerStatefulWidget {
  const AdminSettingsScreen({super.key});

  @override
  ConsumerState<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends ConsumerState<AdminSettingsScreen> {
  Future<void> _editCompanyDetails(CompanySettings current) async {
    final nameCtrl = TextEditingController(text: current.companyName);
    final addrCtrl = TextEditingController(text: current.companyAddress);
    final phoneCtrl = TextEditingController(text: current.companyPhone);
    final emailCtrl = TextEditingController(text: current.companyEmail);
    final taxCtrl = TextEditingController(text: current.taxNumber);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Company Details'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Company Name *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: addrCtrl,
                decoration: const InputDecoration(labelText: 'Address'),
                maxLines: 2,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phoneCtrl,
                decoration: const InputDecoration(labelText: 'Phone'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: emailCtrl,
                decoration: const InputDecoration(labelText: 'Email'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: taxCtrl,
                decoration: const InputDecoration(labelText: 'Tax / GST / VAT Number'),
              ),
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
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      try {
        await ref.read(settingsServiceProvider).updateCompanySettings(
              current.copyWith(
                companyName: nameCtrl.text,
                companyAddress: addrCtrl.text,
                companyPhone: phoneCtrl.text,
                companyEmail: emailCtrl.text,
                taxNumber: taxCtrl.text,
                defaultCurrency: ref.read(currencyProvider).code,
              ),
            );
        ref.invalidate(companySettingsProvider);
        if (mounted) showAppSnackBar(context, 'Company details saved.');
      } catch (e) {
        if (mounted) {
          showAppSnackBar(context, SupabaseService.friendlyError(e), isError: true);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(authControllerProvider).profile;
    final companyAsync = ref.watch(companySettingsProvider);
    final themeMode = ref.watch(themeModeProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Admin Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: theme.colorScheme.primary,
                child: Text(
                  profile?.initials ?? 'A',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                ),
              ),
              title: Text(
                profile?.fullName ?? 'Administrator',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text('${profile?.email ?? ''} • ADMIN'),
            ),
          ),
          const SizedBox(height: 16),
          companyAsync.when(
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
            data: (company) => Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.business_outlined),
                    title: Text(company.companyName),
                    subtitle: Text(
                      company.companyAddress.isNotEmpty
                          ? company.companyAddress
                          : 'Tap to configure company name & details',
                    ),
                    trailing: const Icon(Icons.edit_outlined),
                    onTap: () => _editCompanyDetails(company),
                  ),
                  const Divider(),
                  const CurrencySelectorTile(
                    title: 'Default Currency',
                    subtitle: 'INR, USD, SAR, AED & Arabian currencies',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.category_outlined),
                  title: const Text('Category Management'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const CategoriesScreen()),
                  ),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.autorenew_outlined),
                  title: const Text('Recurring Expense Settings'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const RecurringExpensesScreen()),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.dark_mode_outlined),
                  title: const Text('Dark Theme'),
                  value: themeMode == ThemeMode.dark,
                  onChanged: (v) => ref
                      .read(themeModeProvider.notifier)
                      .setThemeMode(v ? ThemeMode.dark : ThemeMode.light),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.lock_reset_outlined),
                  title: const Text('Change Password'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ChangePasswordScreen()),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: theme.colorScheme.error,
              side: BorderSide(color: theme.colorScheme.error.withValues(alpha: 0.4)),
            ),
            onPressed: () async {
              final ok = await showConfirmDialog(
                context,
                title: 'Sign Out?',
                message: 'Are you sure you want to sign out of Expensey Admin?',
                confirmLabel: 'Sign Out',
              );
              if (ok) {
                if (context.mounted) {
                  Navigator.of(context).popUntil((route) => route.isFirst);
                }
                await ref.read(authControllerProvider.notifier).signOut();
              }
            },
            icon: const Icon(Icons.logout),
            label: const Text('Sign Out'),
          ),
        ],
      ),
    );
  }
}
