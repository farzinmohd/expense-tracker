import 'dart:convert';
import 'dart:io';

import 'package:csv/csv.dart';
import 'package:excel/excel.dart' as xl;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../core/constants/currency_config.dart';
import '../core/utils/date_utils.dart';
import '../models/cash_book_models.dart';
import '../models/company_settings.dart';
import '../models/report_models.dart';

enum ExportFormat { pdf, csv, excel }

class ExportService {
  static Future<File> _saveTempFile(String filename, List<int> bytes) async {
    final dir = await getTemporaryDirectory();
    final safeName = filename.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final file = File('${dir.path}/$safeName');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  static Future<void> shareFile(File file, {String? subject}) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        subject: subject,
      ),
    );
  }

  // ==========================================================================
  // EXPENSE REPORT EXPORTS (User & Admin)
  // ==========================================================================
  static Future<File> generateExpenseReportPdf({
    required ExpenseReportData report,
    required CompanySettings company,
    required AppCurrency currency,
    required String reportTitle,
    String? employeeName,
    bool isAdmin = false,
  }) async {
    final doc = pw.Document();
    final primaryColor = PdfColor.fromHex('#0F4C81');
    final lightBg = PdfColor.fromHex('#F4F6F9');
    final borderColor = PdfColor.fromHex('#CBD5E1');
    String fmt(double v) => currency.format(v, forPdf: true);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      company.companyName,
                      style: pw.TextStyle(
                        fontSize: 18,
                        fontWeight: pw.FontWeight.bold,
                        color: primaryColor,
                      ),
                    ),
                    if (company.companyAddress.isNotEmpty)
                      pw.Text(company.companyAddress,
                          style: const pw.TextStyle(fontSize: 9)),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      reportTitle,
                      style: pw.TextStyle(
                        fontSize: 13,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      'Period: ${report.periodLabel}',
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                    if (employeeName != null)
                      pw.Text(
                        'Employee: $employeeName',
                        style: const pw.TextStyle(fontSize: 9),
                      ),
                    pw.Text(
                      'Generated: ${AppDateUtils.formatDateTime(DateTime.now())}',
                      style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
                    ),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 8),
            pw.Divider(color: primaryColor, thickness: 1.5),
            pw.SizedBox(height: 8),
          ],
        ),
        footer: (context) => pw.Container(
          alignment: pw.Alignment.centerRight,
          margin: const pw.EdgeInsets.only(top: 10),
          child: pw.Text(
            'Expensey  |  Page ${context.pageNumber} of ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
          ),
        ),
        build: (context) => [
          // Summary Strip
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: lightBg,
              border: pw.Border.all(color: borderColor),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                _pdfKpi('Total Expenses', fmt(report.totalExpenses), primaryColor),
                _pdfKpi('Transactions', '${report.transactionCount}', PdfColors.black),
                _pdfKpi('Cash Expenses', fmt(report.cashExpenses), PdfColors.teal800),
                _pdfKpi('Non-Cash', fmt(report.nonCashExpenses), PdfColors.blueGrey800),
                if (isAdmin)
                  _pdfKpi('Total Income', fmt(report.totalIncome), PdfColors.green800),
              ],
            ),
          ),
          pw.SizedBox(height: 16),

          // Category Summary
          pw.Text('Category Summary',
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerDecoration: pw.BoxDecoration(color: primaryColor),
            headerStyle: pw.TextStyle(
              color: PdfColors.white,
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
            ),
            cellStyle: const pw.TextStyle(fontSize: 9),
            border: pw.TableBorder.all(color: borderColor, width: 0.5),
            headers: ['Category', 'Transactions', 'Total (${currency.code})'],
            data: report.categoryBreakdown.isEmpty
                ? [['No records', '0', fmt(0)]]
                : report.categoryBreakdown
                    .map((c) => [c.label, '${c.count}', fmt(c.amount)])
                    .toList(),
          ),
          pw.SizedBox(height: 14),

          // Payment Method Summary
          pw.Text('Payment Method Summary',
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerDecoration: pw.BoxDecoration(color: primaryColor),
            headerStyle: pw.TextStyle(
              color: PdfColors.white,
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
            ),
            cellStyle: const pw.TextStyle(fontSize: 9),
            border: pw.TableBorder.all(color: borderColor, width: 0.5),
            headers: ['Payment Method', 'Transactions', 'Total (${currency.code})'],
            data: report.paymentMethodBreakdown.isEmpty
                ? [['No records', '0', fmt(0)]]
                : report.paymentMethodBreakdown
                    .map((p) => [p.label, '${p.count}', fmt(p.amount)])
                    .toList(),
          ),

          if (isAdmin && report.employeeBreakdown.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            pw.Text('Employee Summary',
                style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headerDecoration: pw.BoxDecoration(color: primaryColor),
              headerStyle: pw.TextStyle(
                color: PdfColors.white,
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
              ),
              cellStyle: const pw.TextStyle(fontSize: 9),
              border: pw.TableBorder.all(color: borderColor, width: 0.5),
              headers: ['Employee', 'Transactions', 'Total (${currency.code})'],
              data: report.employeeBreakdown
                  .map((e) => [e.label, '${e.count}', fmt(e.amount)])
                  .toList(),
            ),
          ],

          pw.SizedBox(height: 16),
          pw.Text('Detailed Transactions',
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerDecoration: pw.BoxDecoration(color: primaryColor),
            headerStyle: pw.TextStyle(
              color: PdfColors.white,
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
            ),
            cellStyle: const pw.TextStyle(fontSize: 8),
            border: pw.TableBorder.all(color: borderColor, width: 0.5),
            headers: isAdmin
                ? ['Date', 'Employee', 'Title', 'Category', 'Method', 'Amount']
                : ['Date', 'Title', 'Category', 'Method', 'Description', 'Amount'],
            data: report.transactions.isEmpty
                ? [
                    isAdmin
                        ? ['-', '-', 'No transactions', '-', '-', fmt(0)]
                        : ['-', 'No transactions', '-', '-', '-', fmt(0)]
                  ]
                : report.transactions
                    .map((t) => isAdmin
                        ? [
                            AppDateUtils.formatMedium(t.expenseDate),
                            t.createdByNameSnapshot,
                            t.title,
                            t.categoryName,
                            t.paymentMethod,
                            fmt(t.amount),
                          ]
                        : [
                            AppDateUtils.formatMedium(t.expenseDate),
                            t.title,
                            t.categoryName,
                            t.paymentMethod,
                            t.description ?? '',
                            fmt(t.amount),
                          ])
                    .toList(),
          ),
        ],
      ),
    );

    final bytes = await doc.save();
    return _saveTempFile(
      'Expensey_${reportTitle}_${AppDateUtils.toIsoDate(report.startDate)}.pdf',
      bytes,
    );
  }

  static pw.Widget _pdfKpi(String label, String value, PdfColor color) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(label, style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey700)),
        pw.SizedBox(height: 2),
        pw.Text(
          value,
          style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: color),
        ),
      ],
    );
  }

  static Future<File> generateExpenseReportCsv({
    required ExpenseReportData report,
    required AppCurrency currency,
    required String filenamePrefix,
    bool includeEmployee = false,
  }) async {
    final rows = <List<dynamic>>[
      [
        'Date',
        if (includeEmployee) 'Employee',
        'Title',
        'Category',
        'Payment Method',
        'Description',
        'Auto Generated',
        'Amount (${currency.code})',
      ],
      ...report.transactions.map((t) => [
            AppDateUtils.toIsoDate(t.expenseDate),
            if (includeEmployee) t.createdByNameSnapshot,
            t.title,
            t.categoryName,
            t.paymentMethod,
            t.description ?? '',
            t.isAutoGenerated ? 'Yes' : 'No',
            t.amount.toStringAsFixed(currency.decimalDigits),
          ]),
    ];

    final csvString = csv.encode(rows);
    return _saveTempFile(
      '${filenamePrefix}_${AppDateUtils.toIsoDate(report.startDate)}.csv',
      utf8.encode('\uFEFF$csvString'),
    );
  }

  static Future<File> generateExpenseReportExcel({
    required ExpenseReportData report,
    required CompanySettings company,
    required AppCurrency currency,
    required String filenamePrefix,
    String? employeeName,
    bool isAdmin = false,
  }) async {
    final workbook = xl.Excel.createExcel();
    final defaultSheet = workbook.getDefaultSheet();
    final summaryName = isAdmin ? 'Company Summary' : 'Expense Summary';
    if (defaultSheet != null) {
      workbook.rename(defaultSheet, summaryName);
    }

    // Sheet 1: Summary
    final s1 = workbook[summaryName];
    s1.appendRow([xl.TextCellValue(company.companyName)]);
    s1.appendRow([xl.TextCellValue(isAdmin ? 'Company Expense Summary' : 'Employee Expense Summary')]);
    if (employeeName != null) {
      s1.appendRow([xl.TextCellValue('Employee'), xl.TextCellValue(employeeName)]);
    }
    s1.appendRow([xl.TextCellValue('Period'), xl.TextCellValue(report.periodLabel)]);
    s1.appendRow([xl.TextCellValue('Currency'), xl.TextCellValue(currency.code)]);
    s1.appendRow([xl.TextCellValue('Generated At'), xl.TextCellValue(AppDateUtils.formatDateTime(DateTime.now()))]);
    s1.appendRow([]);
    s1.appendRow([xl.TextCellValue('Metric'), xl.TextCellValue('Value')]);
    s1.appendRow([xl.TextCellValue('Total Expenses'), xl.DoubleCellValue(report.totalExpenses)]);
    s1.appendRow([xl.TextCellValue('Cash Expenses'), xl.DoubleCellValue(report.cashExpenses)]);
    s1.appendRow([xl.TextCellValue('Non-Cash Expenses'), xl.DoubleCellValue(report.nonCashExpenses)]);
    if (isAdmin) {
      s1.appendRow([xl.TextCellValue('Total Income & Receipts'), xl.DoubleCellValue(report.totalIncome)]);
    }
    s1.appendRow([xl.TextCellValue('Total Transactions'), xl.IntCellValue(report.transactionCount)]);

    // Sheet 2 (Admin only): Cash Book Entries
    if (isAdmin) {
      final cbSheet = workbook['Daily Cash Book'];
      cbSheet.appendRow([
        xl.TextCellValue('Date'),
        xl.TextCellValue('Entry Type'),
        xl.TextCellValue('Description'),
        xl.TextCellValue('Created By'),
        xl.TextCellValue('Amount (${currency.code})'),
      ]);
      for (final e in report.cashBookEntries) {
        cbSheet.appendRow([
          xl.TextCellValue(AppDateUtils.toIsoDate(e.entryDate)),
          xl.TextCellValue(e.entryType),
          xl.TextCellValue(e.description ?? ''),
          xl.TextCellValue(e.createdByNameSnapshot),
          xl.DoubleCellValue(e.amount),
        ]);
      }
    }

    // Sheet 3: Detailed Transactions
    final txSheet = workbook[isAdmin ? 'All Transactions' : 'Detailed Transactions'];
    txSheet.appendRow([
      xl.TextCellValue('Date'),
      if (isAdmin) xl.TextCellValue('Employee'),
      xl.TextCellValue('Title'),
      xl.TextCellValue('Category'),
      xl.TextCellValue('Payment Method'),
      xl.TextCellValue('Description'),
      xl.TextCellValue('Auto Generated'),
      xl.TextCellValue('Amount (${currency.code})'),
    ]);
    for (final t in report.transactions) {
      txSheet.appendRow([
        xl.TextCellValue(AppDateUtils.toIsoDate(t.expenseDate)),
        if (isAdmin) xl.TextCellValue(t.createdByNameSnapshot),
        xl.TextCellValue(t.title),
        xl.TextCellValue(t.categoryName),
        xl.TextCellValue(t.paymentMethod),
        xl.TextCellValue(t.description ?? ''),
        xl.TextCellValue(t.isAutoGenerated ? 'Yes' : 'No'),
        xl.DoubleCellValue(t.amount),
      ]);
    }
    txSheet.appendRow([
      xl.TextCellValue('TOTAL'),
      if (isAdmin) xl.TextCellValue(''),
      xl.TextCellValue(''),
      xl.TextCellValue(''),
      xl.TextCellValue(''),
      xl.TextCellValue(''),
      xl.TextCellValue(''),
      xl.DoubleCellValue(report.totalExpenses),
    ]);

    // Sheet 4 (Admin only): Employee Summary
    if (isAdmin) {
      final empSheet = workbook['Employee Summary'];
      empSheet.appendRow([
        xl.TextCellValue('Employee'),
        xl.TextCellValue('Transactions'),
        xl.TextCellValue('Total (${currency.code})'),
      ]);
      for (final e in report.employeeBreakdown) {
        empSheet.appendRow([
          xl.TextCellValue(e.label),
          xl.IntCellValue(e.count),
          xl.DoubleCellValue(e.amount),
        ]);
      }
    }

    // Sheet 5: Category Summary
    final catSheet = workbook['Category Summary'];
    catSheet.appendRow([
      xl.TextCellValue('Category'),
      xl.TextCellValue('Transactions'),
      xl.TextCellValue('Total (${currency.code})'),
    ]);
    for (final c in report.categoryBreakdown) {
      catSheet.appendRow([
        xl.TextCellValue(c.label),
        xl.IntCellValue(c.count),
        xl.DoubleCellValue(c.amount),
      ]);
    }

    // Sheet 6: Payment Method Summary
    final pmSheet = workbook['Payment Method Summary'];
    pmSheet.appendRow([
      xl.TextCellValue('Payment Method'),
      xl.TextCellValue('Transactions'),
      xl.TextCellValue('Total (${currency.code})'),
    ]);
    for (final p in report.paymentMethodBreakdown) {
      pmSheet.appendRow([
        xl.TextCellValue(p.label),
        xl.IntCellValue(p.count),
        xl.DoubleCellValue(p.amount),
      ]);
    }

    final bytes = workbook.encode();
    if (bytes == null) throw Exception('Failed to encode Excel workbook.');
    return _saveTempFile(
      '${filenamePrefix}_${AppDateUtils.toIsoDate(report.startDate)}.xlsx',
      bytes,
    );
  }

  // ==========================================================================
  // DAILY CASH BOOK STATEMENT EXPORTS (Admin)
  // ==========================================================================
  static Future<File> generateCashBookPdf({
    required DailyCashBookStatement statement,
    required CompanySettings company,
    required AppCurrency currency,
  }) async {
    final doc = pw.Document();
    final primaryColor = PdfColor.fromHex('#0F4C81');
    final borderColor = PdfColor.fromHex('#CBD5E1');
    String fmt(double v) => currency.format(v, forPdf: true);

    pw.Widget rowLine(String label, String value, {bool bold = false, PdfColor? color}) {
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 3),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(label,
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
                  color: color ?? PdfColors.black,
                )),
            pw.Text(value,
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
                  color: color ?? PdfColors.black,
                )),
          ],
        ),
      );
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(company.companyName,
                      style: pw.TextStyle(
                          fontSize: 18, fontWeight: pw.FontWeight.bold, color: primaryColor)),
                  pw.Text('DAILY CASH BOOK STATEMENT',
                      style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text('Date: ${AppDateUtils.formatSlash(statement.date)}',
                      style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                  pw.Text('Generated: ${AppDateUtils.formatDateTime(DateTime.now())}',
                      style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 8),
          pw.Divider(color: primaryColor, thickness: 1.5),
          pw.SizedBox(height: 10),

          rowLine('Opening Cash Balance', fmt(statement.openingBalance), bold: true),
          if (statement.isManualOverride)
            pw.Text('Manual override: ${statement.overrideReason ?? ''}',
                style: const pw.TextStyle(fontSize: 8, color: PdfColors.orange900)),
          rowLine('Income', fmt(statement.income)),
          rowLine('Return Cash', fmt(statement.returnCash)),
          rowLine('Cash Customer', fmt(statement.cashCustomer)),
          rowLine('Other Receipts', fmt(statement.otherReceipts)),
          if (statement.cashAdjustments != 0)
            rowLine('Cash Adjustments', fmt(statement.cashAdjustments)),
          pw.Divider(color: borderColor),
          rowLine('Total Available Cash', fmt(statement.totalAvailableCash),
              bold: true, color: primaryColor),

          pw.SizedBox(height: 14),
          pw.Text('EXPENSE BREAKDOWN BY CATEGORY',
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerDecoration: pw.BoxDecoration(color: primaryColor),
            headerStyle: pw.TextStyle(
                color: PdfColors.white, fontSize: 9, fontWeight: pw.FontWeight.bold),
            cellStyle: const pw.TextStyle(fontSize: 9),
            border: pw.TableBorder.all(color: borderColor, width: 0.5),
            headers: ['Category', 'Txns', 'Cash', 'Non-Cash', 'Total'],
            data: statement.categories
                .map((c) => [
                      c.categoryName,
                      '${c.transactionCount}',
                      fmt(c.cashAmount),
                      fmt(c.nonCashAmount),
                      fmt(c.totalAmount),
                    ])
                .toList(),
          ),
          if (statement.hasDiscrepancy) ...[
            pw.SizedBox(height: 6),
            pw.Text(
              'DISCREPANCY DETECTED: Category sum (${fmt(statement.categorySum)}) vs Total (${fmt(statement.totalExpenses)}) — diff: ${fmt(statement.discrepancy)}',
              style: pw.TextStyle(
                  fontSize: 9, color: PdfColors.red800, fontWeight: pw.FontWeight.bold),
            ),
          ],

          pw.SizedBox(height: 12),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#F4F6F9'),
              border: pw.Border.all(color: primaryColor),
            ),
            child: pw.Column(
              children: [
                rowLine('Total Available Cash', fmt(statement.totalAvailableCash)),
                rowLine('Less: Cash Expenses (Physical Cash)', fmt(statement.cashExpenses)),
                if (statement.otherCashOutflows > 0)
                  rowLine('Less: Other Cash Outflows', fmt(statement.otherCashOutflows)),
                rowLine('Total Company Expenses (All Methods)', fmt(statement.totalExpenses)),
                pw.Divider(color: primaryColor),
                rowLine('CLOSING CASH BALANCE', fmt(statement.closingCashBalance),
                    bold: true, color: primaryColor),
              ],
            ),
          ),

          pw.SizedBox(height: 14),
          pw.Text('PAYMENT METHOD SUMMARY',
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerDecoration: pw.BoxDecoration(color: primaryColor),
            headerStyle: pw.TextStyle(
                color: PdfColors.white, fontSize: 9, fontWeight: pw.FontWeight.bold),
            cellStyle: const pw.TextStyle(fontSize: 9),
            border: pw.TableBorder.all(color: borderColor, width: 0.5),
            headers: ['Payment Method', 'Transactions', 'Amount (${currency.code})'],
            data: statement.paymentMethods
                .map((p) => [p.method, '${p.transactionCount}', fmt(p.totalAmount)])
                .toList(),
          ),

          if (statement.expenses.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            pw.Text('INDIVIDUAL TRANSACTIONS',
                style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headerDecoration: pw.BoxDecoration(color: primaryColor),
              headerStyle: pw.TextStyle(
                  color: PdfColors.white, fontSize: 8.5, fontWeight: pw.FontWeight.bold),
              cellStyle: const pw.TextStyle(fontSize: 8),
              border: pw.TableBorder.all(color: borderColor, width: 0.5),
              headers: ['Employee', 'Title', 'Category', 'Method', 'Amount'],
              data: statement.expenses
                  .map((e) => [
                        e.createdByNameSnapshot,
                        e.title,
                        e.categoryName,
                        e.paymentMethod,
                        fmt(e.amount),
                      ])
                  .toList(),
            ),
          ],
        ],
      ),
    );

    final bytes = await doc.save();
    return _saveTempFile(
      'Expensey_CashBook_${AppDateUtils.toIsoDate(statement.date)}.pdf',
      bytes,
    );
  }

  static Future<File> generateCashBookCsv({
    required DailyCashBookStatement statement,
    required AppCurrency currency,
  }) async {
    final rows = <List<dynamic>>[
      ['Section', 'Date', 'Label/Employee', 'Category/Type', 'Payment Method', 'Description', 'Amount (${currency.code})'],
      ['Opening', AppDateUtils.toIsoDate(statement.date), 'Opening Cash Balance', 'Balance', 'Cash', statement.overrideReason ?? '', statement.openingBalance.toStringAsFixed(currency.decimalDigits)],
      ...statement.entries.map((e) => [
            'Cash Entry',
            AppDateUtils.toIsoDate(e.entryDate),
            e.createdByNameSnapshot,
            e.entryType,
            'Cash',
            e.description ?? '',
            e.amount.toStringAsFixed(currency.decimalDigits),
          ]),
      ...statement.expenses.map((t) => [
            'Expense',
            AppDateUtils.toIsoDate(t.expenseDate),
            t.createdByNameSnapshot,
            t.categoryName,
            t.paymentMethod,
            '${t.title}${t.description != null ? ' - ${t.description}' : ''}',
            t.amount.toStringAsFixed(currency.decimalDigits),
          ]),
      ['Summary', AppDateUtils.toIsoDate(statement.date), 'Total Available Cash', '', 'Cash', '', statement.totalAvailableCash.toStringAsFixed(currency.decimalDigits)],
      ['Summary', AppDateUtils.toIsoDate(statement.date), 'Total Expenses (All)', '', 'All', '', statement.totalExpenses.toStringAsFixed(currency.decimalDigits)],
      ['Summary', AppDateUtils.toIsoDate(statement.date), 'Cash Expenses Only', '', 'Cash', '', statement.cashExpenses.toStringAsFixed(currency.decimalDigits)],
      ['Summary', AppDateUtils.toIsoDate(statement.date), 'Closing Cash Balance', '', 'Cash', '', statement.closingCashBalance.toStringAsFixed(currency.decimalDigits)],
    ];

    final csvString = csv.encode(rows);
    return _saveTempFile(
      'Expensey_CashBook_${AppDateUtils.toIsoDate(statement.date)}.csv',
      utf8.encode('\uFEFF$csvString'),
    );
  }

  static Future<File> generateCashBookExcel({
    required DailyCashBookStatement statement,
    required CompanySettings company,
    required AppCurrency currency,
  }) async {
    final wb = xl.Excel.createExcel();
    final def = wb.getDefaultSheet();
    if (def != null) wb.rename(def, 'Daily Cash Book');

    final s = wb['Daily Cash Book'];
    s.appendRow([xl.TextCellValue(company.companyName)]);
    s.appendRow([xl.TextCellValue('Daily Cash Book Statement')]);
    s.appendRow([xl.TextCellValue('Date'), xl.TextCellValue(AppDateUtils.formatSlash(statement.date))]);
    s.appendRow([xl.TextCellValue('Currency'), xl.TextCellValue(currency.code)]);
    s.appendRow([]);
    s.appendRow([xl.TextCellValue('Line Item'), xl.TextCellValue('Amount (${currency.code})')]);
    s.appendRow([xl.TextCellValue('Opening Cash Balance'), xl.DoubleCellValue(statement.openingBalance)]);
    s.appendRow([xl.TextCellValue('Income'), xl.DoubleCellValue(statement.income)]);
    s.appendRow([xl.TextCellValue('Return Cash'), xl.DoubleCellValue(statement.returnCash)]);
    s.appendRow([xl.TextCellValue('Cash Customer'), xl.DoubleCellValue(statement.cashCustomer)]);
    s.appendRow([xl.TextCellValue('Other Receipts'), xl.DoubleCellValue(statement.otherReceipts)]);
    s.appendRow([xl.TextCellValue('Cash Adjustments'), xl.DoubleCellValue(statement.cashAdjustments)]);
    s.appendRow([xl.TextCellValue('Total Available Cash'), xl.DoubleCellValue(statement.totalAvailableCash)]);
    s.appendRow([xl.TextCellValue('Cash Expenses'), xl.DoubleCellValue(statement.cashExpenses)]);
    s.appendRow([xl.TextCellValue('Other Cash Outflows'), xl.DoubleCellValue(statement.otherCashOutflows)]);
    s.appendRow([xl.TextCellValue('Non-Cash Expenses (Info)'), xl.DoubleCellValue(statement.nonCashExpenses)]);
    s.appendRow([xl.TextCellValue('Total Expenses (All Methods)'), xl.DoubleCellValue(statement.totalExpenses)]);
    s.appendRow([xl.TextCellValue('Closing Cash Balance'), xl.DoubleCellValue(statement.closingCashBalance)]);

    final catSheet = wb['Category Breakdown'];
    catSheet.appendRow([
      xl.TextCellValue('Category'),
      xl.TextCellValue('Transactions'),
      xl.TextCellValue('Cash'),
      xl.TextCellValue('Non-Cash'),
      xl.TextCellValue('Total'),
    ]);
    for (final c in statement.categories) {
      catSheet.appendRow([
        xl.TextCellValue(c.categoryName),
        xl.IntCellValue(c.transactionCount),
        xl.DoubleCellValue(c.cashAmount),
        xl.DoubleCellValue(c.nonCashAmount),
        xl.DoubleCellValue(c.totalAmount),
      ]);
    }

    final pmSheet = wb['Payment Methods'];
    pmSheet.appendRow([xl.TextCellValue('Payment Method'), xl.TextCellValue('Transactions'), xl.TextCellValue('Amount')]);
    for (final p in statement.paymentMethods) {
      pmSheet.appendRow([xl.TextCellValue(p.method), xl.IntCellValue(p.transactionCount), xl.DoubleCellValue(p.totalAmount)]);
    }

    final txSheet = wb['Transactions'];
    txSheet.appendRow([
      xl.TextCellValue('Employee'),
      xl.TextCellValue('Title'),
      xl.TextCellValue('Category'),
      xl.TextCellValue('Payment Method'),
      xl.TextCellValue('Description'),
      xl.TextCellValue('Amount'),
    ]);
    for (final t in statement.expenses) {
      txSheet.appendRow([
        xl.TextCellValue(t.createdByNameSnapshot),
        xl.TextCellValue(t.title),
        xl.TextCellValue(t.categoryName),
        xl.TextCellValue(t.paymentMethod),
        xl.TextCellValue(t.description ?? ''),
        xl.DoubleCellValue(t.amount),
      ]);
    }

    final bytes = wb.encode();
    if (bytes == null) throw Exception('Failed to encode Excel file.');
    return _saveTempFile(
      'Expensey_CashBook_${AppDateUtils.toIsoDate(statement.date)}.xlsx',
      bytes,
    );
  }
}
