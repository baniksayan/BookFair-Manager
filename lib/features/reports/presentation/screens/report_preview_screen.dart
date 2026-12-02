import 'package:excel/excel.dart' hide Border;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/components/app_card.dart';
import '../../../../core/components/palette_switcher_button.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/utils/responsive_layout.dart';
import '../../../book_fairs/presentation/view_models/book_fair_providers.dart';
import '../../domain/models/report_data_models.dart';
import '../../domain/models/report_type.dart';
import '../view_models/reports_providers.dart';

class ReportPreviewScreen extends ConsumerStatefulWidget {
  const ReportPreviewScreen({super.key, required this.reportType, this.fairId});

  final ReportType reportType;
  final String? fairId;

  @override
  ConsumerState<ReportPreviewScreen> createState() =>
      _ReportPreviewScreenState();
}

class _ReportPreviewScreenState extends ConsumerState<ReportPreviewScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  dynamic _reportData;
  bool _isExporting = false;

  @override
  void initState() {
    super.initState();
    _loadReportData();
  }

  Future<void> _loadReportData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final fairs = ref.read(bookFairsStreamProvider).asData?.value ?? [];
      final activeFairId =
          widget.fairId ?? (fairs.isNotEmpty ? fairs.first.id : '');

      if (activeFairId.isEmpty) {
        if (mounted) {
          setState(() {
            _errorMessage = 'No active book fair found. Please create or select a book fair first.';
            _isLoading = false;
          });
        }
        return;
      }

      final aggregator = ref.read(reportDataAggregatorProvider);

      dynamic data;
      switch (widget.reportType) {
        case ReportType.fairPerformance:
          data = await aggregator.aggregateFairPerformance(activeFairId);
          break;
        case ReportType.dailySales:
          data = await aggregator.aggregateDailySales(activeFairId);
          break;
        case ReportType.inventoryValuation:
          data = await aggregator.aggregateInventoryValuation(activeFairId);
          break;
        case ReportType.purchaseSupplier:
          data = await aggregator.aggregatePurchaseSupplier(activeFairId);
          break;
        case ReportType.expenseLiability:
          data = await aggregator.aggregateExpenseLiability(activeFairId);
          break;
        case ReportType.partnerFinancialStatement:
          data = await aggregator.aggregatePartnerFinancialStatement(
            activeFairId,
          );
          break;
        case ReportType.partnerSettlement:
          data = await aggregator.aggregatePartnerSettlement(activeFairId);
          break;
        case ReportType.dailyCashReconciliation:
          data = await aggregator.aggregateDailyCashReconciliation(
            activeFairId,
          );
          break;
        case ReportType.fairClosing:
          data = await aggregator.aggregateFairClosing(activeFairId);
          break;
        default:
          throw UnsupportedError('Unsupported report preview type');
      }

      if (mounted) {
        setState(() {
          _reportData = data;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _exportPdf() async {
    if (_reportData == null) return;
    setState(() => _isExporting = true);
    try {
      final pdfService = ref.read(pdfReportServiceProvider);
      final fileService = ref.read(fileExportServiceProvider);

      List<int> bytes;
      switch (widget.reportType) {
        case ReportType.fairPerformance:
          bytes = await pdfService.generateFairPerformancePdf(_reportData);
          break;
        case ReportType.dailySales:
          bytes = await pdfService.generateDailySalesPdf(_reportData);
          break;
        case ReportType.inventoryValuation:
          bytes = await pdfService.generateInventoryValuationPdf(_reportData);
          break;
        case ReportType.purchaseSupplier:
          bytes = await pdfService.generatePurchaseSupplierPdf(_reportData);
          break;
        case ReportType.expenseLiability:
          bytes = await pdfService.generateExpenseLiabilityPdf(_reportData);
          break;
        case ReportType.partnerFinancialStatement:
          bytes = await pdfService.generatePartnerFinancialStatementPdf(
            _reportData,
          );
          break;
        case ReportType.partnerSettlement:
          bytes = await pdfService.generatePartnerSettlementPdf(_reportData);
          break;
        case ReportType.dailyCashReconciliation:
          bytes = await pdfService.generateDailyCashReconciliationPdf(
            _reportData,
          );
          break;
        case ReportType.fairClosing:
          bytes = await pdfService.generateFairClosingPdf(_reportData);
          break;
        default:
          throw UnsupportedError('Unsupported PDF type');
      }

      final fileName =
          '${widget.reportType.name}_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final path = await fileService.saveExportBytes(
        bytes: bytes,
        fileName: fileName,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.only(bottom: 84, left: 16, right: 16),
            content: const Text('PDF Report generated!'),
            action: SnackBarAction(
              label: 'Share',
              onPressed: () => fileService.shareFile(filePath: path),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('PDF export error: $e')));
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _exportExcel() async {
    if (_reportData == null) return;
    setState(() => _isExporting = true);
    try {
      final excelService = ref.read(excelReportServiceProvider);
      final fileService = ref.read(fileExportServiceProvider);

      final table = _buildExcelTable();

      final bytes = await excelService.generateSingleReportExcel(
        sheetName: table.sheetName,
        headers: table.headers,
        rows: table.rows,
      );

      final fileName =
          '${widget.reportType.name}_${DateTime.now().millisecondsSinceEpoch}.xlsx';
      final path = await fileService.saveExportBytes(
        bytes: bytes,
        fileName: fileName,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.only(bottom: 84, left: 16, right: 16),
            content: const Text('Excel (.xlsx) Workbook exported!'),
            action: SnackBarAction(
              label: 'Share',
              onPressed: () => fileService.shareFile(filePath: path),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Excel export error: $e')));
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _exportCsv() async {
    if (_reportData == null) return;
    setState(() => _isExporting = true);
    try {
      final csvService = ref.read(csvExportServiceProvider);
      final fileService = ref.read(fileExportServiceProvider);

      String csv;
      switch (widget.reportType) {
        case ReportType.fairPerformance:
          csv = csvService.exportFairPerformanceCsv(_reportData);
          break;
        case ReportType.dailySales:
          csv = csvService.exportDailySalesCsv(_reportData);
          break;
        case ReportType.inventoryValuation:
          csv = csvService.exportInventoryCsv(_reportData);
          break;
        case ReportType.purchaseSupplier:
          csv = csvService.exportPurchasesCsv(_reportData);
          break;
        case ReportType.expenseLiability:
          csv = csvService.exportExpensesCsv(_reportData);
          break;
        case ReportType.partnerFinancialStatement:
          csv = csvService.exportPartnerFinancialStatementCsv(_reportData);
          break;
        case ReportType.partnerSettlement:
          csv = csvService.exportPartnerSettlementsCsv(_reportData);
          break;
        case ReportType.dailyCashReconciliation:
          csv = csvService.exportDailyCashReconciliationCsv(_reportData);
          break;
        case ReportType.fairClosing:
          csv = csvService.exportFairClosingCsv(_reportData);
          break;
        default:
          throw UnsupportedError('Unsupported CSV type');
      }

      final fileName =
          '${widget.reportType.name}_${DateTime.now().millisecondsSinceEpoch}.csv';
      final path = await fileService.saveExportText(
        content: csv,
        fileName: fileName,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.only(bottom: 84, left: 16, right: 16),
            content: const Text('CSV (RFC-4180 BOM) exported!'),
            action: SnackBarAction(
              label: 'Share',
              onPressed: () => fileService.shareFile(filePath: path),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('CSV export error: $e')));
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _exportTxt() async {
    if (_reportData == null) return;
    try {
      final txtService = ref.read(txtExportServiceProvider);
      final fileService = ref.read(fileExportServiceProvider);

      String text;
      switch (widget.reportType) {
        case ReportType.fairPerformance:
          text = txtService.formatFairPerformanceTxt(_reportData);
          break;
        case ReportType.dailySales:
          text = txtService.formatDailySalesTxt(_reportData);
          break;
        case ReportType.inventoryValuation:
          text = txtService.formatInventoryValuationTxt(_reportData);
          break;
        case ReportType.purchaseSupplier:
          text = txtService.formatPurchasesTxt(_reportData);
          break;
        case ReportType.expenseLiability:
          text = txtService.formatExpensesTxt(_reportData);
          break;
        case ReportType.partnerFinancialStatement:
          text = txtService.formatPartnerFinancialStatementTxt(_reportData);
          break;
        case ReportType.partnerSettlement:
          text = txtService.formatPartnerSettlementTxt(_reportData);
          break;
        case ReportType.dailyCashReconciliation:
          text = txtService.formatDailyCashReconciliationTxt(_reportData);
          break;
        case ReportType.fairClosing:
          text = txtService.formatFairClosingAuditTxt(_reportData);
          break;
        default:
          throw UnsupportedError('Unsupported TXT type');
      }

      await Clipboard.setData(ClipboardData(text: text));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.only(bottom: 84, left: 16, right: 16),
            content: const Text('Monospaced text copied to clipboard!'),
            action: SnackBarAction(
              label: 'Share',
              onPressed: () => fileService.shareText(
                text: text,
                subject: widget.reportType.displayName,
              ),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Text export error: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = context.textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.reportType.displayName),
        actions: [
          const PaletteSwitcherButton(compact: true),
          const SizedBox(width: AppSpacing.s8),
        ],
      ),
      body: SafeArea(
        child: ResponsiveContentContainer(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _errorMessage != null
              ? Center(
                  child: Padding(
                    padding: AppSpacing.insetAll24,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.error_outline,
                          size: 48,
                          color: colors.error,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Failed to aggregate report data',
                          style: textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _errorMessage!,
                          style: textTheme.bodySmall,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: _loadReportData,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        padding: AppSpacing.insetAll16,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Header card
                            AppCard(
                              child: Padding(
                                padding: AppSpacing.insetAll16,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      widget.reportType.displayName,
                                      style: textTheme.titleLarge?.copyWith(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      widget.reportType.description,
                                      style: textTheme.bodyMedium?.copyWith(
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.verified_outlined,
                                          size: 16,
                                          color: colors.primary,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Strict Reconciliation with Accounting Engine',
                                          style: textTheme.labelSmall?.copyWith(
                                            color: colors.primary,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            const SizedBox(height: AppSpacing.s16),

                            // Summary Preview Container
                            AppCard(
                              child: Padding(
                                padding: AppSpacing.insetAll16,
                                child: _buildSummaryMetricsPreview(
                                  textTheme,
                                  colors,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Action Bar with PDF, Excel, CSV, TXT buttons
                    Container(
                      padding: AppSpacing.insetAll16,
                      decoration: BoxDecoration(
                        color: colors.surface,
                        border: Border(
                          top: BorderSide(
                            color: colors.border.withValues(alpha: 0.5),
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: colors.primary,
                                foregroundColor: colors.onPrimary,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                              ),
                              onPressed: _isExporting ? null : _exportPdf,
                              icon: const Icon(Icons.picture_as_pdf, size: 18),
                              label: const Text('PDF'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green.shade700,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                              ),
                              onPressed: _isExporting ? null : _exportExcel,
                              icon: const Icon(Icons.table_view, size: 18),
                              label: const Text('Excel'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                              ),
                              onPressed: _isExporting ? null : _exportCsv,
                              icon: const Icon(
                                Icons.description_outlined,
                                size: 18,
                              ),
                              label: const Text('CSV'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                              ),
                              onPressed: _isExporting ? null : _exportTxt,
                              icon: const Icon(Icons.share, size: 18),
                              label: const Text('TXT'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  ({String sheetName, List<String> headers, List<List<CellValue>> rows})
  _buildExcelTable() {
    switch (widget.reportType) {
      case ReportType.fairPerformance:
        final d = _reportData as FairPerformanceReportData;
        return (
          sheetName: 'Fair Performance',
          headers: ['Metric', 'Value', 'Notes'],
          rows: [
            [
              TextCellValue('Book Fair'),
              TextCellValue(d.fair.name),
              TextCellValue(d.fair.location),
            ],
            [
              TextCellValue('Status'),
              TextCellValue(d.isClosed ? 'CLOSED' : 'ACTIVE'),
              TextCellValue(
                d.closingDate != null
                    ? DateFormatter.formatDisplay(d.closingDate!)
                    : '',
              ),
            ],
            [
              TextCellValue('Gross Sales Revenue (INR)'),
              DoubleCellValue(d.grossSalesPaise / 100.0),
              TextCellValue('${d.receiptCount} receipts'),
            ],
            [
              TextCellValue('Refunds / Returns (INR)'),
              DoubleCellValue(d.refundsPaise / 100.0),
              TextCellValue(''),
            ],
            [
              TextCellValue('Net Sales Revenue (INR)'),
              DoubleCellValue(d.netSalesRevenuePaise / 100.0),
              TextCellValue('${d.totalUnitsSold} copies sold'),
            ],
            [
              TextCellValue('Total Discounts (INR)'),
              DoubleCellValue(d.totalDiscountsPaise / 100.0),
              TextCellValue(''),
            ],
            [
              TextCellValue('COGS / Realized Cost (INR)'),
              DoubleCellValue(d.cogsPaise / 100.0),
              TextCellValue(''),
            ],
            [
              TextCellValue('Gross Profit (INR)'),
              DoubleCellValue(d.grossProfitPaise / 100.0),
              TextCellValue(''),
            ],
            [
              TextCellValue('Operating Expenses (INR)'),
              DoubleCellValue(d.operatingExpensesPaise / 100.0),
              TextCellValue(''),
            ],
            [
              TextCellValue('Net Profit (INR)'),
              DoubleCellValue(d.netProfitPaise / 100.0),
              TextCellValue(''),
            ],
            [
              TextCellValue('Distributable Profit (INR)'),
              DoubleCellValue(d.distributableProfitPaise / 100.0),
              TextCellValue(
                'Holdback: ${CurrencyFormatter.formatPaise(d.totalHoldbackPaise)}',
              ),
            ],
            [
              TextCellValue('Remaining Stock Valuation (INR)'),
              DoubleCellValue(d.remainingInventoryValuationPaise / 100.0),
              TextCellValue('At weighted average cost'),
            ],
          ],
        );
      case ReportType.dailySales:
        final d = _reportData as DailySalesReportData;
        return (
          sheetName: 'Daily Sales',
          headers: [
            'Date',
            'Receipts',
            'Units Sold',
            'Gross Sales (INR)',
            'Discounts (INR)',
            'Refunds (INR)',
            'Net Sales (INR)',
            'Cash (INR)',
            'UPI (INR)',
            'Gross Profit (INR)',
          ],
          rows: [
            for (final r in d.rows)
              [
                TextCellValue(DateFormatter.formatDisplay(r.date)),
                IntCellValue(r.receiptCount),
                IntCellValue(r.totalQuantitySold),
                DoubleCellValue(r.grossSalesPaise / 100.0),
                DoubleCellValue(r.discountsPaise / 100.0),
                DoubleCellValue(r.refundsPaise / 100.0),
                DoubleCellValue(r.netSalesPaise / 100.0),
                DoubleCellValue(r.cashCollectionsPaise / 100.0),
                DoubleCellValue(r.upiCollectionsPaise / 100.0),
                DoubleCellValue(r.grossProfitPaise / 100.0),
              ],
          ],
        );
      case ReportType.inventoryValuation:
        final d = _reportData as InventoryValuationReportData;
        return (
          sheetName: 'Inventory Valuation',
          headers: [
            'Book Title',
            'Author',
            'ISBN',
            'Available Qty',
            'Sold Qty',
            'Damaged Qty',
            'Unit Cost (INR)',
            'Stock Valuation (INR)',
          ],
          rows: [
            for (final r in d.rows)
              [
                TextCellValue(r.title),
                TextCellValue(r.author),
                TextCellValue(r.isbn),
                IntCellValue(r.availableStock),
                IntCellValue(r.sales),
                IntCellValue(r.damaged),
                DoubleCellValue(r.unitCostPaise / 100.0),
                DoubleCellValue(r.totalValuationPaise / 100.0),
              ],
          ],
        );
      case ReportType.purchaseSupplier:
        final d = _reportData as PurchaseSupplierReportData;
        return (
          sheetName: 'Purchase Batches',
          headers: [
            'Batch #',
            'Supplier',
            'Invoice #',
            'Date',
            'Qty',
            'Total Value (INR)',
            'Paid (INR)',
            'Balance Due (INR)',
            'Status',
          ],
          rows: [
            for (final r in d.rows)
              [
                TextCellValue(r.batchNumber),
                TextCellValue(r.supplierName),
                TextCellValue(r.invoiceNumber),
                TextCellValue(DateFormatter.formatDisplay(r.purchaseDate)),
                IntCellValue(r.totalQuantity),
                DoubleCellValue(r.totalPurchaseValuePaise / 100.0),
                DoubleCellValue(r.paidAmountPaise / 100.0),
                DoubleCellValue(r.outstandingBalancePaise / 100.0),
                TextCellValue(r.paymentStatus),
              ],
          ],
        );
      case ReportType.expenseLiability:
        final d = _reportData as ExpenseLiabilityReportData;
        return (
          sheetName: 'Expense Liability',
          headers: [
            'Title',
            'Category',
            'Date',
            'Vendor / Partner',
            'Amount (INR)',
            'Paid (INR)',
            'Outstanding (INR)',
            'Source',
          ],
          rows: [
            for (final r in d.rows)
              [
                TextCellValue(r.title),
                TextCellValue(r.categoryName),
                TextCellValue(DateFormatter.formatDisplay(r.expenseDate)),
                TextCellValue(r.vendorOrPartner),
                DoubleCellValue(r.amountPaise / 100.0),
                DoubleCellValue(r.paidAmountPaise / 100.0),
                DoubleCellValue(r.outstandingPaise / 100.0),
                TextCellValue(r.paymentSource),
              ],
          ],
        );
      case ReportType.partnerFinancialStatement:
        final d = _reportData as PartnerFinancialStatementData;
        return (
          sheetName: 'Partner Statements',
          headers: [
            'Partner',
            'Cash Invested (INR)',
            'In-Kind Contrib (INR)',
            'Loans Due (INR)',
            'Reimbursements Due (INR)',
            'Profit Share (INR)',
            'Net Position (INR)',
          ],
          rows: [
            for (final r in d.rows)
              [
                TextCellValue(r.partnerName),
                DoubleCellValue(r.cashInvestmentPaise / 100.0),
                DoubleCellValue(r.nonCashContributionPaise / 100.0),
                DoubleCellValue(r.outstandingLoanDebtPaise / 100.0),
                DoubleCellValue(r.outstandingReimbursementsPaise / 100.0),
                DoubleCellValue(r.profitSharePaise / 100.0),
                DoubleCellValue(r.netBalancePaise / 100.0),
              ],
          ],
        );
      case ReportType.partnerSettlement:
        final d = _reportData as PartnerSettlementReportData;
        return (
          sheetName: 'Partner Settlement',
          headers: [
            'Partner',
            'Equity Share %',
            'Profit/Loss Share (INR)',
            'Reimbursements (INR)',
            'Loans (INR)',
            'Capital Return (INR)',
            'Previous Payouts (INR)',
            'Net Payable (INR)',
          ],
          rows: [
            for (final r in d.rows)
              [
                TextCellValue(r.partnerName),
                DoubleCellValue(r.sharePercentage),
                DoubleCellValue(r.profitOrLossSharePaise / 100.0),
                DoubleCellValue(r.outstandingReimbursementsPaise / 100.0),
                DoubleCellValue(r.outstandingLoanPaise / 100.0),
                DoubleCellValue(r.agreedCapitalReturnPaise / 100.0),
                DoubleCellValue(r.previousPayoutsPaise / 100.0),
                DoubleCellValue(r.netPayablePaise / 100.0),
              ],
          ],
        );
      case ReportType.dailyCashReconciliation:
        final d = _reportData as DailyCashReconciliationReportData;
        return (
          sheetName: 'Cash Reconciliation',
          headers: [
            'Date',
            'Opening Float (INR)',
            'Cash Sales (INR)',
            'Cash Refunds (INR)',
            'Cash Expenses (INR)',
            'Expected Cash (INR)',
            'Actual Cash (INR)',
            'Cash Diff (INR)',
            'UPI Diff (INR)',
          ],
          rows: [
            for (final r in d.rows)
              [
                TextCellValue(DateFormatter.formatDisplay(r.date)),
                DoubleCellValue(r.openingFloatPaise / 100.0),
                DoubleCellValue(r.cashSalesPaise / 100.0),
                DoubleCellValue(r.cashRefundsPaise / 100.0),
                DoubleCellValue(r.cashExpensesPaise / 100.0),
                DoubleCellValue(r.expectedClosingCashPaise / 100.0),
                DoubleCellValue(r.actualPhysicalCashPaise / 100.0),
                DoubleCellValue(r.cashDiscrepancyPaise / 100.0),
                DoubleCellValue(r.upiDiscrepancyPaise / 100.0),
              ],
          ],
        );
      case ReportType.fairClosing:
        final d = _reportData as FairClosingReportData;
        return (
          sheetName: 'Fair Closing',
          headers: [
            'Partner',
            'Profit Share (INR)',
            'Reimbursement Due (INR)',
            'Loan Due (INR)',
            'Capital Return (INR)',
            'Final Net Payable (INR)',
          ],
          rows: [
            for (final s in d.partnerSettlements)
              [
                TextCellValue(s.partnerName),
                DoubleCellValue(s.profitSharePaise / 100.0),
                DoubleCellValue(s.outstandingReimbursementPaise / 100.0),
                DoubleCellValue(s.outstandingLoanPaise / 100.0),
                DoubleCellValue(s.capitalReturnedPaise / 100.0),
                DoubleCellValue(s.netPayablePaise / 100.0),
              ],
          ],
        );
      default:
        return (
          sheetName: widget.reportType.name,
          headers: ['Report Type', 'Details'],
          rows: [
            [
              TextCellValue(widget.reportType.displayName),
              TextCellValue('Generated ${DateTime.now().toIso8601String()}'),
            ],
          ],
        );
    }
  }

  Widget _buildSummaryMetricsPreview(TextTheme textTheme, dynamic colors) {
    if (_reportData == null) return const SizedBox.shrink();

    Widget metricRow(String label, String value, {bool isHighlight = false}) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                label,
                style: textTheme.bodyMedium?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ),
            Text(
              value,
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: isHighlight ? colors.primary : colors.textPrimary,
              ),
            ),
          ],
        ),
      );
    }

    Widget itemRow(String title, String subtitle, String trailing) {
      return Container(
        margin: const EdgeInsets.only(top: 8.0),
        padding: AppSpacing.insetAll12,
        decoration: BoxDecoration(
          color: colors.surfaceSecondary,
          borderRadius: AppRadius.brSmall,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colors.textPrimary,
                    ),
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              trailing,
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.primary,
              ),
            ),
          ],
        ),
      );
    }

    final children = <Widget>[
      Text(
        'Live Audit Data Preview',
        style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
      ),
      const Divider(height: 20),
    ];

    switch (widget.reportType) {
      case ReportType.fairPerformance:
        final d = _reportData as FairPerformanceReportData;
        children.addAll([
          metricRow('Book Fair', d.fair.name),
          metricRow('Fair Status', d.isClosed ? 'CLOSED' : 'ACTIVE'),
          metricRow(
            'Gross Sales (${d.receiptCount} receipts)',
            CurrencyFormatter.formatPaise(d.grossSalesPaise),
          ),
          metricRow(
            'Refunds & Discounts',
            CurrencyFormatter.formatPaise(
              d.refundsPaise + d.totalDiscountsPaise,
            ),
          ),
          metricRow(
            'Net Sales (${d.totalUnitsSold} copies)',
            CurrencyFormatter.formatPaise(d.netSalesRevenuePaise),
            isHighlight: true,
          ),
          metricRow(
            'Cost of Goods Sold (COGS)',
            CurrencyFormatter.formatPaise(d.cogsPaise),
          ),
          metricRow(
            'Operating Expenses',
            CurrencyFormatter.formatPaise(d.operatingExpensesPaise),
          ),
          metricRow(
            'Net Profit',
            CurrencyFormatter.formatPaise(d.netProfitPaise),
            isHighlight: true,
          ),
          metricRow(
            'Distributable Profit',
            CurrencyFormatter.formatPaise(d.distributableProfitPaise),
          ),
          metricRow(
            'Remaining Stock Valuation',
            CurrencyFormatter.formatPaise(d.remainingInventoryValuationPaise),
          ),
        ]);
        break;
      case ReportType.dailySales:
        final d = _reportData as DailySalesReportData;
        children.addAll([
          metricRow('Total Receipts', '${d.totalReceipts}'),
          metricRow('Total Units Sold', '${d.totalUnitsSold}'),
          metricRow(
            'Net Sales Revenue',
            CurrencyFormatter.formatPaise(d.totalNetSalesPaise),
            isHighlight: true,
          ),
          metricRow(
            'Gross Profit',
            CurrencyFormatter.formatPaise(d.totalGrossProfitPaise),
          ),
          if (d.rows.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                'No sales recorded for this selection.',
                style: textTheme.bodySmall?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            )
          else
            ...d.rows.map(
              (r) => itemRow(
                DateFormatter.formatDisplay(r.date),
                '${r.receiptCount} receipts • ${r.totalQuantitySold} copies',
                CurrencyFormatter.formatPaise(r.netSalesPaise),
              ),
            ),
        ]);
        break;
      case ReportType.inventoryValuation:
        final d = _reportData as InventoryValuationReportData;
        children.addAll([
          metricRow('Available Titles', '${d.totalAvailableTitles}'),
          metricRow('Total Available Copies', '${d.totalAvailableCopies}'),
          metricRow(
            'Total Stock Valuation',
            CurrencyFormatter.formatPaise(d.totalValuationPaise),
            isHighlight: true,
          ),
          ...d.rows.map(
            (r) => itemRow(
              r.title,
              'Avail: ${r.availableStock} • Sold: ${r.sales} • Unit Cost: ${CurrencyFormatter.formatPaise(r.unitCostPaise)}',
              CurrencyFormatter.formatPaise(r.totalValuationPaise),
            ),
          ),
        ]);
        break;
      case ReportType.purchaseSupplier:
        final d = _reportData as PurchaseSupplierReportData;
        children.addAll([
          metricRow('Total Batches', '${d.rows.length}'),
          metricRow('Total Copies Procured', '${d.totalQuantityProcured}'),
          metricRow(
            'Total Purchase Value',
            CurrencyFormatter.formatPaise(d.totalPurchasesPaise),
            isHighlight: true,
          ),
          metricRow(
            'Total Paid',
            CurrencyFormatter.formatPaise(d.totalPaidPaise),
          ),
          metricRow(
            'Outstanding Payable',
            CurrencyFormatter.formatPaise(d.totalOutstandingPaise),
          ),
          ...d.rows.map(
            (r) => itemRow(
              '${r.batchNumber} — ${r.supplierName}',
              '${r.totalQuantity} copies • Paid ${CurrencyFormatter.formatPaise(r.paidAmountPaise)} • ${r.paymentStatus}',
              CurrencyFormatter.formatPaise(r.totalPurchaseValuePaise),
            ),
          ),
        ]);
        break;
      case ReportType.expenseLiability:
        final d = _reportData as ExpenseLiabilityReportData;
        children.addAll([
          metricRow('Expense Records', '${d.rows.length}'),
          metricRow(
            'Total Incurred',
            CurrencyFormatter.formatPaise(d.totalIncurredExpensesPaise),
            isHighlight: true,
          ),
          metricRow(
            'Paid vs Outstanding',
            '${CurrencyFormatter.formatPaise(d.totalPaidExpensesPaise)} / ${CurrencyFormatter.formatPaise(d.totalOutstandingPayablesPaise)}',
          ),
          ...d.rows.map(
            (r) => itemRow(
              r.title,
              '${r.categoryName} • ${r.vendorOrPartner} (${r.paymentSource})',
              CurrencyFormatter.formatPaise(r.amountPaise),
            ),
          ),
        ]);
        break;
      case ReportType.partnerFinancialStatement:
        final d = _reportData as PartnerFinancialStatementData;
        children.addAll([
          metricRow(
            'Total Cash Invested',
            CurrencyFormatter.formatPaise(d.totalInvestmentsPaise),
          ),
          metricRow(
            'Total In-Kind / Time',
            CurrencyFormatter.formatPaise(d.totalNonCashPaise),
          ),
          metricRow(
            'Total Net Payable to Partners',
            CurrencyFormatter.formatPaise(d.totalNetPayableToPartnersPaise),
            isHighlight: true,
          ),
          ...d.rows.map(
            (r) => itemRow(
              r.partnerName,
              'Equity ${CurrencyFormatter.formatPaise(r.totalEquityPaise)} • Profit ${CurrencyFormatter.formatPaise(r.profitSharePaise)} • Reimb ${CurrencyFormatter.formatPaise(r.outstandingReimbursementsPaise)}',
              CurrencyFormatter.formatPaise(r.netBalancePaise),
            ),
          ),
        ]);
        break;
      case ReportType.partnerSettlement:
        final d = _reportData as PartnerSettlementReportData;
        children.addAll([
          metricRow(
            'Distributable Profit',
            CurrencyFormatter.formatPaise(d.distributableProfitPaise),
            isHighlight: true,
          ),
          metricRow(
            'Total Settlement Payable',
            CurrencyFormatter.formatPaise(d.totalSettlementPayablePaise),
          ),
          ...d.rows.map(
            (r) => itemRow(
              '${r.partnerName} (${r.sharePercentage.toStringAsFixed(1)}%)',
              'Share ${CurrencyFormatter.formatPaise(r.profitOrLossSharePaise)} • Capital Return ${CurrencyFormatter.formatPaise(r.agreedCapitalReturnPaise)}',
              CurrencyFormatter.formatPaise(r.netPayablePaise),
            ),
          ),
        ]);
        break;
      case ReportType.dailyCashReconciliation:
        final d = _reportData as DailyCashReconciliationReportData;
        children.addAll([
          metricRow('Reconciled Days', '${d.rows.length}'),
          metricRow(
            'Total Discrepancy',
            CurrencyFormatter.formatPaise(d.totalDiscrepancyPaise),
            isHighlight: true,
          ),
          ...d.rows.map(
            (r) => itemRow(
              DateFormatter.formatDisplay(r.date),
              'Expected ${CurrencyFormatter.formatPaise(r.expectedClosingCashPaise)} • Actual ${CurrencyFormatter.formatPaise(r.actualPhysicalCashPaise)}',
              CurrencyFormatter.formatPaise(r.cashDiscrepancyPaise),
            ),
          ),
        ]);
        break;
      case ReportType.fairClosing:
        final d = _reportData as FairClosingReportData;
        children.addAll([
          metricRow('Fair Name', d.fair.name),
          metricRow(
            'Closing Status',
            d.snapshot.isReopened ? 'REOPENED' : 'CLOSED',
          ),
          metricRow(
            'Closed On',
            DateFormatter.formatDisplay(d.snapshot.closedAt),
          ),
          ...d.partnerSettlements.map(
            (s) => itemRow(
              s.partnerName,
              'Profit Share ${CurrencyFormatter.formatPaise(s.profitSharePaise)} • Capital ${CurrencyFormatter.formatPaise(s.capitalReturnedPaise)}',
              CurrencyFormatter.formatPaise(s.netPayablePaise),
            ),
          ),
        ]);
        break;
      default:
        children.add(
          Text(
            'Ready for export.',
            style: textTheme.bodyMedium?.copyWith(color: colors.textSecondary),
          ),
        );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }
}
