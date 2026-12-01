import 'dart:convert';
import 'dart:typed_data';

import 'package:intl/intl.dart';

import '../../domain/models/report_data_models.dart';
import 'bengali_raster_engine.dart';
import 'printer_models.dart';

/// Formats sales receipts and customer return vouchers into standard ESC/POS binary command streams.
/// Supports 58mm (32 columns) and 80mm (48 columns) paper widths, bold styling, alignments, paper cut,
/// cash drawer kicks, duplicate markings, and Bengali raster rendering.
class EscPosReceiptFormatter {
  const EscPosReceiptFormatter({
    this.bengaliRasterEngine = const BengaliRasterEngine(),
  });

  final BengaliRasterEngine bengaliRasterEngine;

  static final DateFormat _dateTimeFormat = DateFormat('dd/MM/yyyy hh:mm a');

  // ESC/POS Command Byte Sequences
  static const List<int> cmdInit = [0x1B, 0x40]; // ESC @ - Initialize printer
  static const List<int> cmdAlignLeft = [
    0x1B,
    0x61,
    0x00,
  ]; // ESC a 0 - Align left
  static const List<int> cmdAlignCenter = [
    0x1B,
    0x61,
    0x01,
  ]; // ESC a 1 - Align center
  static const List<int> cmdAlignRight = [
    0x1B,
    0x61,
    0x02,
  ]; // ESC a 2 - Align right
  static const List<int> cmdBoldOn = [0x1B, 0x45, 0x01]; // ESC E 1 - Bold on
  static const List<int> cmdBoldOff = [0x1B, 0x45, 0x00]; // ESC E 0 - Bold off
  static const List<int> cmdDoubleHeight = [
    0x1D,
    0x21,
    0x01,
  ]; // GS ! 1 - Double height
  static const List<int> cmdDoubleWidth = [
    0x1D,
    0x21,
    0x10,
  ]; // GS ! 16 - Double width
  static const List<int> cmdDoubleSize = [
    0x1D,
    0x21,
    0x11,
  ]; // GS ! 17 - Double height + width
  static const List<int> cmdNormalSize = [
    0x1D,
    0x21,
    0x00,
  ]; // GS ! 0 - Normal text size
  static const List<int> cmdPaperCut = [
    0x1D,
    0x56,
    0x42,
    0x00,
  ]; // GS V B 0 - Partial/Full cut
  static const List<int> cmdDrawerKick = [
    0x1B,
    0x70,
    0x00,
    0x19,
    0xFA,
  ]; // ESC p 0 25 250 - Drawer kick

  /// Generates the raw binary ESC/POS stream for a Sales Receipt.
  Uint8List formatSaleReceipt({
    required ReceiptReportData receipt,
    required PrinterConfig config,
    bool isDuplicate = false,
  }) {
    final buffer = <int>[];
    final colWidth = config.paperWidth.columnWidth;

    // 1. Initialize printer
    buffer.addAll(cmdInit);

    // 2. Duplicate header flag if reprinting
    if (isDuplicate || receipt.isDuplicateCopy) {
      buffer.addAll(cmdAlignCenter);
      buffer.addAll(cmdBoldOn);
      buffer.addAll(cmdDoubleHeight);
      buffer.addAll(_encodeText('*** DUPLICATE COPY ***\n'));
      buffer.addAll(cmdNormalSize);
      buffer.addAll(cmdBoldOff);
      buffer.addAll(_encodeText('${"-" * colWidth}\n'));
    }

    // 3. Header: Business & Fair name
    buffer.addAll(cmdAlignCenter);
    buffer.addAll(cmdBoldOn);
    buffer.addAll(cmdDoubleHeight);
    buffer.addAll(_encodeText('${receipt.businessName}\n'));
    buffer.addAll(cmdNormalSize);
    buffer.addAll(_encodeText('${receipt.fair.name}\n'));
    if (receipt.fair.location.isNotEmpty) {
      buffer.addAll(_encodeText('${receipt.fair.location}\n'));
    }
    buffer.addAll(cmdBoldOff);

    // If fair name contains Bengali, also embed raster banner if enabled
    if (config.enableBengaliRaster &&
        bengaliRasterEngine.containsBengali(receipt.fair.name)) {
      final raster = bengaliRasterEngine.generateTestRasterBanner(
        text: receipt.fair.name,
        paperWidth: config.paperWidth,
      );
      buffer.addAll(raster);
    }

    // Metadata lines
    buffer.addAll(_encodeText('Receipt: ${receipt.receipt.receiptNumber}\n'));
    buffer.addAll(
      _encodeText(
        'Date: ${_dateTimeFormat.format(receipt.receipt.createdAt)}\n',
      ),
    );
    buffer.addAll(_encodeText('Cashier: ${receipt.cashierName}\n'));
    if (receipt.customerName != null && receipt.customerName!.isNotEmpty) {
      buffer.addAll(_encodeText('Customer: ${receipt.customerName}\n'));
    }
    if (receipt.customerPhone != null && receipt.customerPhone!.isNotEmpty) {
      buffer.addAll(_encodeText('Phone: ${receipt.customerPhone}\n'));
    }

    // Separator line
    buffer.addAll(cmdAlignLeft);
    buffer.addAll(_encodeText('${"-" * colWidth}\n'));

    // 4. Items Table
    if (config.paperWidth == PaperWidth.mm80) {
      // 80mm table: 48 columns -> Item(26) Qty(4) Rate(8) Total(10)
      buffer.addAll(cmdBoldOn);
      buffer.addAll(
        _encodeText(
          _formatRow4('ITEM', 'QTY', 'RATE', 'TOTAL', [26, 4, 8, 10]),
        ),
      );
      buffer.addAll(cmdBoldOff);
      buffer.addAll(_encodeText('${"-" * colWidth}\n'));

      for (final item in receipt.receipt.items) {
        final title = item.bookTitle.length > 25
            ? '${item.bookTitle.substring(0, 23)}..'
            : item.bookTitle;
        final qty = '${item.quantity}';
        final rate = (item.unitSellingPricePaise / 100.0).toStringAsFixed(2);
        final total = (item.lineTotalPaise / 100.0).toStringAsFixed(2);
        buffer.addAll(
          _encodeText(_formatRow4(title, qty, rate, total, [26, 4, 8, 10])),
        );
      }
    } else {
      // 58mm table: 32 columns -> Item(16) Qty(4) Amt(12)
      buffer.addAll(cmdBoldOn);
      buffer.addAll(
        _encodeText(_formatRow3('ITEM', 'QTY', 'TOTAL', [16, 4, 12])),
      );
      buffer.addAll(cmdBoldOff);
      buffer.addAll(_encodeText('${"-" * colWidth}\n'));

      for (final item in receipt.receipt.items) {
        final title = item.bookTitle.length > 15
            ? '${item.bookTitle.substring(0, 13)}..'
            : item.bookTitle;
        final qty = '${item.quantity}';
        final total = (item.lineTotalPaise / 100.0).toStringAsFixed(2);
        buffer.addAll(_encodeText(_formatRow3(title, qty, total, [16, 4, 12])));
      }
    }

    // Separator
    buffer.addAll(_encodeText('${"-" * colWidth}\n'));

    // 5. Financial Totals
    buffer.addAll(cmdAlignLeft);
    buffer.addAll(
      _encodeText(
        _formatSummaryRow(
          'Gross Total:',
          receipt.receipt.subtotalAmountPaise,
          colWidth,
        ),
      ),
    );
    if (receipt.receipt.discountAmountPaise > 0) {
      buffer.addAll(
        _encodeText(
          _formatSummaryRow(
            'Discount:',
            -receipt.receipt.discountAmountPaise,
            colWidth,
          ),
        ),
      );
    }

    buffer.addAll(_encodeText('${"-" * colWidth}\n'));

    // Highlighted Net Payable
    buffer.addAll(cmdBoldOn);
    buffer.addAll(cmdDoubleHeight);
    buffer.addAll(
      _encodeText(
        _formatSummaryRow(
          'NET TOTAL:',
          receipt.receipt.totalAmountPaise,
          colWidth,
        ),
      ),
    );
    buffer.addAll(cmdNormalSize);
    buffer.addAll(cmdBoldOff);

    buffer.addAll(_encodeText('${"-" * colWidth}\n'));

    // 6. Payment Breakdown
    if (receipt.receipt.tenderedAmountPaise != null) {
      buffer.addAll(
        _encodeText(
          _formatSummaryRow(
            'Tendered:',
            receipt.receipt.tenderedAmountPaise!,
            colWidth,
          ),
        ),
      );
    }
    if (receipt.receipt.changeAmountPaise != null &&
        receipt.receipt.changeAmountPaise! > 0) {
      buffer.addAll(
        _encodeText(
          _formatSummaryRow(
            'Change:',
            receipt.receipt.changeAmountPaise!,
            colWidth,
          ),
        ),
      );
    }

    // 7. Footer
    buffer.addAll(cmdAlignCenter);
    buffer.addAll(_encodeText('\nThank you for shopping with us!\n'));
    buffer.addAll(
      _encodeText('Please retain receipt for exchange within 3 days\n'),
    );

    // 8. Feed lines
    final feedCount = config.feedLines.clamp(1, 10);
    buffer.addAll([0x1B, 0x64, feedCount]); // ESC d n

    // 9. Paper Cut
    if (config.enablePaperCut) {
      buffer.addAll(cmdPaperCut);
    }

    return Uint8List.fromList(buffer);
  }

  /// Generates the raw binary ESC/POS stream for a Customer Return Voucher / Credit Note.
  Uint8List formatRefundReceipt({
    required ReceiptReportData refund,
    required PrinterConfig config,
    bool isDuplicate = false,
  }) {
    final buffer = <int>[];
    final colWidth = config.paperWidth.columnWidth;

    buffer.addAll(cmdInit);

    // Header
    buffer.addAll(cmdAlignCenter);
    buffer.addAll(cmdBoldOn);
    buffer.addAll(cmdDoubleHeight);
    buffer.addAll(_encodeText('*** REFUND CREDIT NOTE ***\n'));
    if (isDuplicate || refund.isDuplicateCopy) {
      buffer.addAll(_encodeText('(DUPLICATE)\n'));
    }
    buffer.addAll(cmdNormalSize);
    buffer.addAll(_encodeText('${refund.businessName}\n'));
    buffer.addAll(_encodeText('${refund.fair.name}\n'));
    buffer.addAll(cmdBoldOff);

    buffer.addAll(_encodeText('Receipt: ${refund.receipt.receiptNumber}\n'));
    if (refund.originalReceiptNumber != null) {
      buffer.addAll(
        _encodeText('Orig Receipt: ${refund.originalReceiptNumber}\n'),
      );
    }
    buffer.addAll(
      _encodeText(
        'Date: ${_dateTimeFormat.format(refund.receipt.createdAt)}\n',
      ),
    );
    buffer.addAll(_encodeText('Cashier: ${refund.cashierName}\n'));

    buffer.addAll(cmdAlignLeft);
    buffer.addAll(_encodeText('${"-" * colWidth}\n'));

    // Items
    buffer.addAll(cmdBoldOn);
    buffer.addAll(
      _encodeText(_formatRow3('RETURNED ITEM', 'QTY', 'REFUND', [16, 4, 12])),
    );
    buffer.addAll(cmdBoldOff);
    buffer.addAll(_encodeText('${"-" * colWidth}\n'));

    for (final item in refund.receipt.items) {
      final title = item.bookTitle.length > 15
          ? '${item.bookTitle.substring(0, 13)}..'
          : item.bookTitle;
      final qty = '${item.quantity}';
      final total = (item.lineTotalPaise / 100.0).toStringAsFixed(2);
      buffer.addAll(_encodeText(_formatRow3(title, qty, total, [16, 4, 12])));
    }

    buffer.addAll(_encodeText('${"-" * colWidth}\n'));

    // Refund Total
    buffer.addAll(cmdBoldOn);
    buffer.addAll(cmdDoubleHeight);
    buffer.addAll(
      _encodeText(
        _formatSummaryRow(
          'TOTAL REFUNDED:',
          refund.receipt.totalAmountPaise,
          colWidth,
        ),
      ),
    );
    buffer.addAll(cmdNormalSize);
    buffer.addAll(cmdBoldOff);

    buffer.addAll(cmdAlignCenter);
    buffer.addAll(
      _encodeText('\nAuthorized Signature: ____________________\n'),
    );

    final feedCount = config.feedLines.clamp(1, 10);
    buffer.addAll([0x1B, 0x64, feedCount]);

    if (config.enablePaperCut) {
      buffer.addAll(cmdPaperCut);
    }

    return Uint8List.fromList(buffer);
  }

  /// Generates a hardware Test Print page to verify connectivity, feed, character sets, and cuts.
  Uint8List formatTestReceipt({required PrinterConfig config}) {
    final buffer = <int>[];
    final colWidth = config.paperWidth.columnWidth;

    buffer.addAll(cmdInit);
    buffer.addAll(cmdAlignCenter);
    buffer.addAll(cmdBoldOn);
    buffer.addAll(cmdDoubleHeight);
    buffer.addAll(_encodeText('BOOKFAIR MANAGER\n'));
    buffer.addAll(_encodeText('THERMAL PRINTER TEST\n'));
    buffer.addAll(cmdNormalSize);
    buffer.addAll(cmdBoldOff);

    buffer.addAll(_encodeText('${"-" * colWidth}\n'));
    buffer.addAll(cmdAlignLeft);
    buffer.addAll(
      _encodeText('Interface: ${config.connectionType.displayName}\n'),
    );
    buffer.addAll(
      _encodeText('Paper Width: ${config.paperWidth.displayName}\n'),
    );
    buffer.addAll(
      _encodeText('Dot Width: ${config.paperWidth.dotWidth} dots\n'),
    );
    buffer.addAll(_encodeText('Column Width: $colWidth chars\n'));
    buffer.addAll(_encodeText('Encoding: ${config.characterEncoding}\n'));
    buffer.addAll(
      _encodeText(
        'Test Timestamp: ${_dateTimeFormat.format(DateTime.now())}\n',
      ),
    );
    buffer.addAll(_encodeText('${"-" * colWidth}\n'));

    // Alignments demonstration
    buffer.addAll(cmdAlignLeft);
    buffer.addAll(_encodeText('Left Aligned Text\n'));
    buffer.addAll(cmdAlignCenter);
    buffer.addAll(_encodeText('Centered Text\n'));
    buffer.addAll(cmdAlignRight);
    buffer.addAll(_encodeText('Right Aligned Text\n'));

    // Raster test
    if (config.enableBengaliRaster) {
      buffer.addAll(cmdAlignCenter);
      buffer.addAll(_encodeText('\n--- 1-Bit Raster Banner Test ---\n'));
      buffer.addAll(
        bengaliRasterEngine.generateTestRasterBanner(
          text: 'TEST BANNER',
          paperWidth: config.paperWidth,
        ),
      );
    }

    buffer.addAll(cmdAlignCenter);
    buffer.addAll(_encodeText('\n*** HARDWARE TEST PASSED ***\n'));

    final feedCount = config.feedLines.clamp(1, 10);
    buffer.addAll([0x1B, 0x64, feedCount]);

    if (config.enablePaperCut) {
      buffer.addAll(cmdPaperCut);
    }

    return Uint8List.fromList(buffer);
  }

  // Helper formatting routines
  List<int> _encodeText(String text) {
    return latin1.encode(text);
  }

  String _formatSummaryRow(String label, int amountPaise, int totalCols) {
    final formattedAmt = (amountPaise / 100.0).toStringAsFixed(2);
    final spaces = totalCols - label.length - formattedAmt.length;
    if (spaces > 0) {
      return '$label${" " * spaces}$formattedAmt\n';
    }
    return '$label $formattedAmt\n';
  }

  String _formatRow3(String col1, String col2, String col3, List<int> widths) {
    final c1 = col1.padRight(widths[0]);
    final c2 = col2.padLeft(widths[1]);
    final c3 = col3.padLeft(widths[2]);
    return '$c1$c2$c3\n';
  }

  String _formatRow4(
    String col1,
    String col2,
    String col3,
    String col4,
    List<int> widths,
  ) {
    final c1 = col1.padRight(widths[0]);
    final c2 = col2.padLeft(widths[1]);
    final c3 = col3.padLeft(widths[2]);
    final c4 = col4.padLeft(widths[3]);
    return '$c1$c2$c3$c4\n';
  }
}
