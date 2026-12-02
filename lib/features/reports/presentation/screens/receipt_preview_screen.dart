import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/components/palette_switcher_button.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/responsive_layout.dart';
import '../../domain/models/report_data_models.dart';
import '../view_models/reports_providers.dart';

class ReceiptPreviewScreen extends ConsumerStatefulWidget {
  const ReceiptPreviewScreen({super.key, required this.receiptData});

  final ReceiptReportData receiptData;

  @override
  ConsumerState<ReceiptPreviewScreen> createState() =>
      _ReceiptPreviewScreenState();
}

class _ReceiptPreviewScreenState extends ConsumerState<ReceiptPreviewScreen> {
  bool _isDuplicate = false;
  bool _isPrinting = false;
  bool _isExporting = false;

  Future<void> _printThermal() async {
    setState(() => _isPrinting = true);
    try {
      final printerService = ref.read(thermalPrinterServiceProvider);
      bool success;
      if (widget.receiptData.isRefundReceipt) {
        success = await printerService.printRefundReceipt(
          widget.receiptData,
          isDuplicate: _isDuplicate,
        );
      } else {
        success = await printerService.printSaleReceipt(
          widget.receiptData,
          isDuplicate: _isDuplicate,
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              success
                  ? 'Receipt sent to thermal printer successfully!'
                  : 'Failed to send receipt to printer. Check connection.',
            ),
            backgroundColor: success
                ? Colors.green.shade800
                : Colors.red.shade800,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Thermal printing error: $e')));
      }
    } finally {
      if (mounted) setState(() => _isPrinting = false);
    }
  }

  Future<void> _sharePdf() async {
    setState(() => _isExporting = true);
    try {
      final pdfService = ref.read(pdfReportServiceProvider);
      final fileService = ref.read(fileExportServiceProvider);

      final bytes = widget.receiptData.isRefundReceipt
          ? await pdfService.generateReturnRefundReceiptPdf(widget.receiptData)
          : await pdfService.generateSalesReceiptPdf(widget.receiptData);

      final fileName =
          'Receipt_${widget.receiptData.receipt.receiptNumber}.pdf';
      final path = await fileService.saveExportBytes(
        bytes: bytes,
        fileName: fileName,
      );

      if (mounted) {
        await fileService.shareFile(
          filePath: path,
          subject: 'Receipt ${widget.receiptData.receipt.receiptNumber}',
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('PDF Receipt export error: $e')));
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _shareText() async {
    try {
      final txtService = ref.read(txtExportServiceProvider);
      final fileService = ref.read(fileExportServiceProvider);

      final text = widget.receiptData.isRefundReceipt
          ? txtService.formatReturnRefundReceiptTxt(widget.receiptData)
          : txtService.formatSalesReceiptTxt(widget.receiptData);

      await fileService.shareText(
        text: text,
        subject: 'Receipt ${widget.receiptData.receipt.receiptNumber}',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Text Receipt share error: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = context.textTheme;
    final r = widget.receiptData;

    return Scaffold(
      appBar: AppBar(
        title: Text(r.isRefundReceipt ? 'Refund Voucher' : 'Sales Receipt'),
        actions: [
          IconButton(
            icon: const Icon(Icons.print_outlined),
            tooltip: 'Printer Settings',
            onPressed: () => context.pushNamed(RouteNames.thermalPrinters),
          ),
          const PaletteSwitcherButton(compact: true),
          const SizedBox(width: AppSpacing.s8),
        ],
      ),
      body: SafeArea(
        child: ResponsiveContentContainer(
          child: Column(
            children: [
              // Duplicate Toggle Bar
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                color: colors.surfaceContainerHighest.withValues(alpha: 0.3),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.content_copy_outlined,
                          size: 18,
                          color: colors.onSurface.withValues(alpha: 0.7),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Mark as Duplicate Copy',
                          style: textTheme.bodyMedium,
                        ),
                      ],
                    ),
                    Switch(
                      value: _isDuplicate,
                      onChanged: (val) => setState(() => _isDuplicate = val),
                    ),
                  ],
                ),
              ),

              // Visual Thermal Receipt View
              Expanded(
                child: SingleChildScrollView(
                  padding: AppSpacing.insetAll16,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 380),
                      child: Container(
                        padding: AppSpacing.insetAll20,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: AppRadius.brSmall,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_isDuplicate)
                              Center(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  margin: const EdgeInsets.only(bottom: 8),
                                  decoration: BoxDecoration(
                                    border: Border.all(color: Colors.black87),
                                  ),
                                  child: const Text(
                                    '*** DUPLICATE COPY ***',
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontWeight: FontWeight.bold,
                                      color: Colors.black,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ),

                            // Store Header
                            Text(
                              r.businessName,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: Colors.black,
                              ),
                            ),
                            Text(
                              r.fair.name,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                                color: Colors.black87,
                              ),
                            ),
                            if (r.fair.location.isNotEmpty)
                              Text(
                                r.fair.location,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 11,
                                  color: Colors.black54,
                                ),
                              ),

                            const Divider(color: Colors.black54, height: 20),

                            // Receipt Details
                            _receiptMonoRow(
                              'Receipt:',
                              r.receipt.receiptNumber,
                            ),
                            _receiptMonoRow(
                              'Date:',
                              '${r.receipt.createdAt.day.toString().padLeft(2, '0')}/${r.receipt.createdAt.month.toString().padLeft(2, '0')}/${r.receipt.createdAt.year}',
                            ),
                            _receiptMonoRow('Cashier:', r.cashierName),
                            if (r.customerName != null &&
                                r.customerName!.isNotEmpty)
                              _receiptMonoRow('Customer:', r.customerName!),

                            const Divider(color: Colors.black54, height: 20),

                            // Items Table
                            ...r.receipt.items.map(
                              (item) => Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 3,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.bookTitle,
                                      style: const TextStyle(
                                        fontFamily: 'monospace',
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                        color: Colors.black87,
                                      ),
                                    ),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          '  ${item.quantity} x ${(item.unitSellingPricePaise / 100.0).toStringAsFixed(2)}',
                                          style: const TextStyle(
                                            fontFamily: 'monospace',
                                            fontSize: 11,
                                            color: Colors.black54,
                                          ),
                                        ),
                                        Text(
                                          (item.lineTotalPaise / 100.0)
                                              .toStringAsFixed(2),
                                          style: const TextStyle(
                                            fontFamily: 'monospace',
                                            fontWeight: FontWeight.w600,
                                            fontSize: 12,
                                            color: Colors.black87,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            const Divider(color: Colors.black54, height: 20),

                            // Financial Totals
                            _receiptMonoRow(
                              'Subtotal:',
                              (r.receipt.subtotalAmountPaise / 100.0)
                                  .toStringAsFixed(2),
                            ),
                            if (r.receipt.discountAmountPaise > 0)
                              _receiptMonoRow(
                                'Discount:',
                                '-${(r.receipt.discountAmountPaise / 100.0).toStringAsFixed(2)}',
                              ),

                            const Divider(color: Colors.black, height: 16),

                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'NET TOTAL:',
                                  style: TextStyle(
                                    fontFamily: 'monospace',
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: Colors.black,
                                  ),
                                ),
                                Text(
                                  (r.receipt.totalAmountPaise / 100.0)
                                      .toStringAsFixed(2),
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: Colors.black,
                                  ),
                                ),
                              ],
                            ),

                            const Divider(color: Colors.black, height: 16),

                            if (r.receipt.tenderedAmountPaise != null)
                              _receiptMonoRow(
                                'Tendered:',
                                (r.receipt.tenderedAmountPaise! / 100.0)
                                    .toStringAsFixed(2),
                              ),
                            if (r.receipt.changeAmountPaise != null &&
                                r.receipt.changeAmountPaise! > 0)
                              _receiptMonoRow(
                                'Change:',
                                (r.receipt.changeAmountPaise! / 100.0)
                                    .toStringAsFixed(2),
                              ),

                            const SizedBox(height: 16),
                            const Text(
                              'Thank you for your visit!\nPlease retain receipt for exchange within 3 days.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 10,
                                color: Colors.black54,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // Action Toolbar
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
                      flex: 2,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: colors.primary,
                          foregroundColor: colors.onPrimary,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: _isPrinting ? null : _printThermal,
                        icon: _isPrinting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.print_rounded),
                        label: Text(
                          _isPrinting ? 'Printing...' : 'Print Thermal',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: _isExporting ? null : _sharePdf,
                        icon: const Icon(Icons.picture_as_pdf, size: 18),
                        label: const Text('PDF'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: _shareText,
                        icon: const Icon(Icons.share, size: 18),
                        label: const Text('Text'),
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

  Widget _receiptMonoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 11,
              color: Colors.black54,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
        ],
      ),
    );
  }
}
