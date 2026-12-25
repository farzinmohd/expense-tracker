import 'package:material_ui/material_ui.dart';

import '../../services/export_service.dart';

Future<void> showExportFormatSheet(
  BuildContext context, {
  required String title,
  required Future<void> Function(ExportFormat format) onSelected,
}) async {
  await showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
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
            'Choose a format to generate and share or save.',
            style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                  color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 12),
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: Color(0xFFFEE2E2),
              child: Icon(Icons.picture_as_pdf_outlined, color: Color(0xFFDC2626)),
            ),
            title: const Text('PDF Report (.pdf)'),
            subtitle: const Text('Printable, professionally formatted statement'),
            onTap: () {
              Navigator.of(ctx).pop();
              onSelected(ExportFormat.pdf);
            },
          ),
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: Color(0xFFDCFCE7),
              child: Icon(Icons.table_chart_outlined, color: Color(0xFF15803D)),
            ),
            title: const Text('Excel Workbook (.xlsx)'),
            subtitle: const Text('Multiple sheets with summaries and tables'),
            onTap: () {
              Navigator.of(ctx).pop();
              onSelected(ExportFormat.excel);
            },
          ),
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: Color(0xFFDBEAFE),
              child: Icon(Icons.description_outlined, color: Color(0xFF2563EB)),
            ),
            title: const Text('CSV File (.csv)'),
            subtitle: const Text('One transaction per row for spreadsheets'),
            onTap: () {
              Navigator.of(ctx).pop();
              onSelected(ExportFormat.csv);
            },
          ),
        ],
      ),
    ),
  );
}
