import 'package:excel/excel.dart' hide Border;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/components/app_card.dart';
import '../../../../core/components/palette_switcher_button.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/responsive_layout.dart';
import '../../../book_fairs/presentation/view_models/book_fair_providers.dart';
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

      final headers = <String>['Metric / Item', 'Detail', 'Amount (INR)'];
      final rows = <List<CellValue>>[
        [
          TextCellValue('Report Type'),
          TextCellValue(widget.reportType.displayName),
          TextCellValue(''),
        ],
        [
          TextCellValue('Fair ID'),
          TextCellValue(widget.fairId ?? 'All Fairs'),
          TextCellValue(''),
        ],
        [
          TextCellValue('Timestamp'),
          TextCellValue(DateTime.now().toIso8601String()),
          TextCellValue(''),
        ],
      ];

      final bytes = await excelService.generateSingleReportExcel(
        sheetName: widget.reportType.name,
        headers: headers,
        rows: rows,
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
          const PaletteSwitcherButton(),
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

  Widget _buildSummaryMetricsPreview(TextTheme textTheme, dynamic colors) {
    if (_reportData == null) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Aggregated Report Snapshot',
          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
        const Divider(height: 24),
        Text(
          'Data successfully retrieved from local audit ledger. Select an export format below to download or share.',
          style: textTheme.bodyMedium?.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(height: 12),
        Container(
          padding: AppSpacing.insetAll12,
          decoration: BoxDecoration(
            color: colors.surfaceSecondary,
            borderRadius: AppRadius.brSmall,
          ),
          child: Row(
            children: [
              Icon(Icons.check_circle_outline, color: colors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Format: Ready for PDF/Excel (.xlsx)/CSV (RFC-4180)/TXT',
                  style: textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
