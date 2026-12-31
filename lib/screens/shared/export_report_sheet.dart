import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/common_widgets.dart';
import '../../services/export_service.dart';

Future<void> showExportFormatSheet(
  BuildContext context, {
  required String title,
  required Future<void> Function(ExportFormat format) onSelected,
}) async {
  await showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              'Select a format to generate and share',
              style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                    color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 16),
            SurfaceGroup(
              children: [
                _ExportOption(
                  icon: Icons.picture_as_pdf_outlined,
                  title: 'PDF Document',
                  subtitle: 'Clean printable report (.pdf)',
                  onTap: () {
                    Navigator.of(ctx).pop();
                    onSelected(ExportFormat.pdf);
                  },
                ),
                _ExportOption(
                  icon: Icons.table_chart_outlined,
                  title: 'Excel Workbook',
                  subtitle: 'Summary and detail sheets (.xlsx)',
                  onTap: () {
                    Navigator.of(ctx).pop();
                    onSelected(ExportFormat.excel);
                  },
                ),
                _ExportOption(
                  icon: Icons.description_outlined,
                  title: 'CSV Spreadsheet',
                  subtitle: 'Raw rows for Excel or Sheets (.csv)',
                  onTap: () {
                    Navigator.of(ctx).pop();
                    onSelected(ExportFormat.csv);
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _ExportOption extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ExportOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: AppColors.primarySoft,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: theme.colorScheme.primary, size: 20),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right, size: 20),
      onTap: onTap,
    );
  }
}
