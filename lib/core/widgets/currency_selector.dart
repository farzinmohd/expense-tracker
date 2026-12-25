import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/settings_provider.dart';
import '../constants/currency_config.dart';

class CurrencySelectorTile extends ConsumerWidget {
  final String title;
  final String subtitle;

  const CurrencySelectorTile({
    super.key,
    this.title = 'Display Currency',
    this.subtitle = 'INR, USD, SAR, AED & Arabian currencies',
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(currencyProvider);

    return ListTile(
      leading: const Icon(Icons.currency_exchange_outlined),
      title: Text(title),
      subtitle: Text('${current.name} (${current.code}) • $subtitle'),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => showModalBottomSheet(
        context: context,
        showDragHandle: true,
        builder: (ctx) => ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            Text(
              'Select Currency',
              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            for (final c in CurrencyConfig.supported)
              ListTile(
                leading: CircleAvatar(
                  radius: 18,
                  child: Text(
                    c.code,
                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
                  ),
                ),
                title: Text(c.name),
                subtitle: Text('${c.code} (${c.symbol})'),
                trailing: c.code == current.code
                    ? Icon(Icons.check_circle, color: Theme.of(ctx).colorScheme.primary)
                    : null,
                onTap: () {
                  ref.read(currencyProvider.notifier).setCurrency(c);
                  Navigator.of(ctx).pop();
                },
              ),
          ],
        ),
      ),
    );
  }
}
