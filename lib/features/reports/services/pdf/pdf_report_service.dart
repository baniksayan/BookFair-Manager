import 'dart:io';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:bookfair_manager/core/utils/currency_formatter.dart';

import '../../domain/models/report_data_models.dart';

/// Professional PDF document generator for BookFair Manager.
/// Implements 11 distinct corporate-grade financial statements, audits, and customer receipts.
class PdfReportService {
  const PdfReportService({
    this.businessName = 'BookFair Manager',
    this.brandSubtitle = 'Multi-Partner Book Fair Management ERP',
  });

  final String businessName;
  final String brandSubtitle;

  static pw.ThemeData? _cachedTheme;

  static Future<pw.Font?> _loadFontAsset(String assetPath) async {
    try {
      final data = await rootBundle.load(assetPath);
      return pw.Font.ttf(data);
    } catch (_) {
      try {
        final file = File(assetPath);
        if (await file.exists()) {
          final bytes = await file.readAsBytes();
          return pw.Font.ttf(bytes.buffer.asByteData());
        }
      } catch (_) {}
      return null;
    }
  }

  static Future<pw.ThemeData?> _getUnicodeTheme() async {
    if (_cachedTheme != null) return _cachedTheme;
    final base = await _loadFontAsset('assets/fonts/Roboto-Regular.ttf');
    final bold = await _loadFontAsset('assets/fonts/Roboto-Bold.ttf');
    final italic = await _loadFontAsset('assets/fonts/Roboto-Italic.ttf');
    final boldItalic = await _loadFontAsset(
      'assets/fonts/Roboto-BoldItalic.ttf',
    );
    if (base == null) return null;
    _cachedTheme = pw.ThemeData.withFont(
      base: base,
      bold: bold ?? base,
      italic: italic ?? base,
      boldItalic: boldItalic ?? bold ?? base,
    );
    return _cachedTheme;
  }

  Future<pw.Document> _createDocument() async {
    final theme = await _getUnicodeTheme();
    return pw.Document(theme: theme);
  }

  static final DateFormat _dateFormat = DateFormat('dd MMM yyyy, hh:mm a');
  static final DateFormat _dateOnlyFormat = DateFormat('dd MMM yyyy');

  static const PdfColor _primaryColor = PdfColor.fromInt(
    0xFF4A0E17,
  ); // Deep Burgundy
  static const PdfColor _secondaryColor = PdfColor.fromInt(0xFF7A1C28);
  static const PdfColor _accentColor = PdfColor.fromInt(
    0xFFD4AF37,
  ); // Warm Gold
  static const PdfColor _textDark = PdfColor.fromInt(0xFF1E1E1E);
  static const PdfColor _textMuted = PdfColor.fromInt(0xFF666666);
  static const PdfColor _bgLight = PdfColor.fromInt(0xFFF9F7F5);
  static const PdfColor _borderLight = PdfColor.fromInt(0xFFE2DCD5);
  static const PdfColor _dangerRed = PdfColor.fromInt(0xFFC62828);
  static const PdfColor _successGreen = PdfColor.fromInt(0xFF2E7D32);

  // ---------------------------------------------------------------------------
  // 1. FAIR PERFORMANCE REPORT PDF
  // ---------------------------------------------------------------------------
  Future<Uint8List> generateFairPerformancePdf(
    FairPerformanceReportData data,
  ) async {
    final pdf = await _createDocument();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        header: (context) => _buildHeader(
          'FAIR PERFORMANCE & P&L REPORT',
          data.fair.name,
          data.fair.location,
          data.generatedAt,
        ),
        footer: (context) => _buildFooter(context),
        build: (context) => [
          pw.SizedBox(height: 12),
          _buildMetricsGrid([
            _MetricItem(
              'Gross Sales',
              CurrencyFormatter.formatPaise(data.grossSalesPaise),
            ),
            _MetricItem(
              'Total Refunds',
              CurrencyFormatter.formatPaise(data.refundsPaise),
              isNegative: data.refundsPaise > 0,
            ),
            _MetricItem(
              'Net Sales Revenue',
              CurrencyFormatter.formatPaise(data.netSalesRevenuePaise),
              isBold: true,
            ),
            _MetricItem('Units Sold', '${data.totalUnitsSold} copies'),
            _MetricItem(
              'Cost of Goods Sold (COGS)',
              CurrencyFormatter.formatPaise(data.cogsPaise),
            ),
            _MetricItem(
              'Gross Profit',
              CurrencyFormatter.formatPaise(data.grossProfitPaise),
              isBold: true,
            ),
            _MetricItem(
              'Incurred Expenses',
              CurrencyFormatter.formatPaise(data.operatingExpensesPaise),
            ),
            _MetricItem(
              'Operating Net Profit',
              CurrencyFormatter.formatPaise(data.netProfitPaise),
              isBold: true,
              isHighlight: true,
            ),
            _MetricItem(
              'Provisional Cost Holdback',
              CurrencyFormatter.formatPaise(data.totalHoldbackPaise),
            ),
            _MetricItem(
              'Distributable Profit',
              CurrencyFormatter.formatPaise(data.distributableProfitPaise),
              isBold: true,
              isSuccess: true,
            ),
            _MetricItem(
              'Remaining Stock Valuation',
              CurrencyFormatter.formatPaise(
                data.remainingInventoryValuationPaise,
              ),
            ),
            _MetricItem(
              'Closing Status',
              data.isClosed ? 'FORMALLY CLOSED' : 'ACTIVE / OPEN',
            ),
          ]),
          pw.SizedBox(height: 20),
          pw.Text(
            'Executive Summary & Operating Invariants',
            style: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 12,
              color: _primaryColor,
            ),
          ),
          pw.Divider(color: _accentColor, thickness: 1),
          pw.Paragraph(
            text:
                'This performance report certifies all sales counter receipts, customer returns, procurement cost basises, and fair operating expenses. Gross sales volume comprises ${data.receiptCount} completed POS transactions. Realized profits are calculated on an accrual basis with provisional supplier costs held back until invoice finalization.',
            style: const pw.TextStyle(
              fontSize: 9,
              color: _textDark,
              lineSpacing: 2,
            ),
          ),
        ],
      ),
    );

    return pdf.save();
  }

  // ---------------------------------------------------------------------------
  // 2. DAILY SALES REPORT PDF
  // ---------------------------------------------------------------------------
  Future<Uint8List> generateDailySalesPdf(DailySalesReportData data) async {
    final pdf = await _createDocument();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(32),
        header: (context) => _buildHeader(
          'DAILY SALES BREAKDOWN REPORT',
          data.fair.name,
          data.fair.location,
          data.generatedAt,
        ),
        footer: (context) => _buildFooter(context),
        build: (context) => [
          pw.SizedBox(height: 12),
          pw.TableHelper.fromTextArray(
            headers: [
              'Date',
              'Receipts',
              'Copies Sold',
              'Gross Sales',
              'Discounts',
              'Refunds',
              'Net Sales',
              'Cash',
              'UPI',
              'Other',
              'Gross Profit',
            ],
            data: data.rows
                .map(
                  (r) => [
                    _dateOnlyFormat.format(r.date),
                    '${r.receiptCount}',
                    '${r.totalQuantitySold}',
                    CurrencyFormatter.formatPaise(r.grossSalesPaise),
                    CurrencyFormatter.formatPaise(r.discountsPaise),
                    CurrencyFormatter.formatPaise(r.refundsPaise),
                    CurrencyFormatter.formatPaise(r.netSalesPaise),
                    CurrencyFormatter.formatPaise(r.cashCollectionsPaise),
                    CurrencyFormatter.formatPaise(r.upiCollectionsPaise),
                    CurrencyFormatter.formatPaise(r.otherCollectionsPaise),
                    CurrencyFormatter.formatPaise(r.grossProfitPaise),
                  ],
                )
                .toList(),
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 9,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(color: _primaryColor),
            cellStyle: const pw.TextStyle(fontSize: 8, color: _textDark),
            cellAlignment: pw.Alignment.centerRight,
            cellAlignments: {0: pw.Alignment.centerLeft},
            oddRowDecoration: const pw.BoxDecoration(color: _bgLight),
          ),
          pw.SizedBox(height: 12),
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: _borderLight),
              color: _bgLight,
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'GRAND TOTALS (${data.rows.length} DAYS):',
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 9,
                    color: _primaryColor,
                  ),
                ),
                pw.Text(
                  'Total Receipts: ${data.totalReceipts}  |  Copies: ${data.totalUnitsSold}  |  Net: ${CurrencyFormatter.formatPaise(data.totalNetSalesPaise)}  |  Profit: ${CurrencyFormatter.formatPaise(data.totalGrossProfitPaise)}',
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 9,
                    color: _primaryColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return pdf.save();
  }

  // ---------------------------------------------------------------------------
  // 3. INVENTORY & STOCK VALUATION REPORT PDF
  // ---------------------------------------------------------------------------
  Future<Uint8List> generateInventoryValuationPdf(
    InventoryValuationReportData data,
  ) async {
    final pdf = await _createDocument();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(32),
        header: (context) => _buildHeader(
          'INVENTORY AUDIT & STOCK VALUATION',
          data.fair.name,
          data.fair.location,
          data.generatedAt,
        ),
        footer: (context) => _buildFooter(context),
        build: (context) => [
          pw.SizedBox(height: 12),
          pw.TableHelper.fromTextArray(
            headers: [
              'Title & Author',
              'ISBN',
              'Condition',
              'Opening',
              'Inflow (+)',
              'Sales (-)',
              'Return (+)',
              'Loss (-)',
              'Available',
              'Unit Cost',
              'Valuation',
            ],
            data: data.rows
                .map(
                  (r) => [
                    '${r.title}\nby ${r.author}',
                    r.isbn.isNotEmpty ? r.isbn : 'N/A',
                    r.condition,
                    '${r.openingStock}',
                    '+${r.purchases + r.contributions + r.transfersIn}',
                    '-${r.sales}',
                    '+${r.returns}',
                    '-${r.damaged + r.transfersOut}',
                    '${r.availableStock}',
                    CurrencyFormatter.formatPaise(r.unitCostPaise),
                    CurrencyFormatter.formatPaise(r.totalValuationPaise),
                  ],
                )
                .toList(),
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 8,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(color: _primaryColor),
            cellStyle: const pw.TextStyle(fontSize: 7, color: _textDark),
            cellAlignment: pw.Alignment.centerRight,
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.center,
            },
            oddRowDecoration: const pw.BoxDecoration(color: _bgLight),
          ),
          pw.SizedBox(height: 12),
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: _borderLight),
              color: _bgLight,
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'AUDITED STOCK TOTALS:',
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 9,
                    color: _primaryColor,
                  ),
                ),
                pw.Text(
                  'Catalog Titles: ${data.totalAvailableTitles}  |  Available Copies: ${data.totalAvailableCopies}  |  Total Valuation: ${CurrencyFormatter.formatPaise(data.totalValuationPaise)}',
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 9,
                    color: _primaryColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return pdf.save();
  }

  // ---------------------------------------------------------------------------
  // 4. PURCHASE AND SUPPLIER REPORT PDF
  // ---------------------------------------------------------------------------
  Future<Uint8List> generatePurchaseSupplierPdf(
    PurchaseSupplierReportData data,
  ) async {
    final pdf = await _createDocument();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        header: (context) => _buildHeader(
          'PROCUREMENT & SUPPLIER REPORT',
          data.fair.name,
          data.fair.location,
          data.generatedAt,
        ),
        footer: (context) => _buildFooter(context),
        build: (context) => [
          pw.SizedBox(height: 12),
          pw.TableHelper.fromTextArray(
            headers: [
              'Invoice / Batch',
              'Supplier',
              'Date',
              'Qty',
              'Total Value',
              'Paid',
              'Outstanding',
              'Status',
            ],
            data: data.rows
                .map(
                  (r) => [
                    r.batchNumber,
                    r.supplierName,
                    _dateOnlyFormat.format(r.purchaseDate),
                    '${r.totalQuantity}',
                    CurrencyFormatter.formatPaise(r.totalPurchaseValuePaise),
                    CurrencyFormatter.formatPaise(r.paidAmountPaise),
                    CurrencyFormatter.formatPaise(r.outstandingBalancePaise),
                    r.paymentStatus.toUpperCase(),
                  ],
                )
                .toList(),
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 9,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(color: _primaryColor),
            cellStyle: const pw.TextStyle(fontSize: 8, color: _textDark),
            cellAlignment: pw.Alignment.centerRight,
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.center,
              7: pw.Alignment.center,
            },
            oddRowDecoration: const pw.BoxDecoration(color: _bgLight),
          ),
          pw.SizedBox(height: 12),
          _buildMetricsGrid([
            _MetricItem(
              'Total Purchases',
              CurrencyFormatter.formatPaise(data.totalPurchasesPaise),
              isBold: true,
            ),
            _MetricItem(
              'Total Paid to Vendors',
              CurrencyFormatter.formatPaise(data.totalPaidPaise),
            ),
            _MetricItem(
              'Outstanding Vendor Debt',
              CurrencyFormatter.formatPaise(data.totalOutstandingPaise),
              isHighlight: data.totalOutstandingPaise > 0,
            ),
            _MetricItem(
              'Total Copies Procured',
              '${data.totalQuantityProcured} units',
            ),
          ]),
        ],
      ),
    );

    return pdf.save();
  }

  // ---------------------------------------------------------------------------
  // 5. EXPENSE AND LIABILITY REPORT PDF
  // ---------------------------------------------------------------------------
  Future<Uint8List> generateExpenseLiabilityPdf(
    ExpenseLiabilityReportData data,
  ) async {
    final pdf = await _createDocument();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        header: (context) => _buildHeader(
          'OPERATIONAL EXPENSE & LIABILITIES',
          data.fair.name,
          data.fair.location,
          data.generatedAt,
        ),
        footer: (context) => _buildFooter(context),
        build: (context) => [
          pw.SizedBox(height: 12),
          pw.TableHelper.fromTextArray(
            headers: [
              'Expense Title',
              'Category',
              'Date',
              'Payee / Vendor',
              'Amount',
              'Paid',
              'Outstanding',
            ],
            data: data.rows
                .map(
                  (r) => [
                    r.title,
                    r.categoryName,
                    _dateOnlyFormat.format(r.expenseDate),
                    r.vendorOrPartner,
                    CurrencyFormatter.formatPaise(r.amountPaise),
                    CurrencyFormatter.formatPaise(r.paidAmountPaise),
                    CurrencyFormatter.formatPaise(r.outstandingPaise),
                  ],
                )
                .toList(),
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 9,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(color: _primaryColor),
            cellStyle: const pw.TextStyle(fontSize: 8, color: _textDark),
            cellAlignment: pw.Alignment.centerRight,
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.center,
              3: pw.Alignment.centerLeft,
            },
            oddRowDecoration: const pw.BoxDecoration(color: _bgLight),
          ),
          pw.SizedBox(height: 12),
          _buildMetricsGrid([
            _MetricItem(
              'Total Incurred Expenses',
              CurrencyFormatter.formatPaise(data.totalIncurredExpensesPaise),
              isBold: true,
            ),
            _MetricItem(
              'Settled Expenses',
              CurrencyFormatter.formatPaise(data.totalPaidExpensesPaise),
            ),
            _MetricItem(
              'Outstanding Vendor Payables',
              CurrencyFormatter.formatPaise(data.totalOutstandingPayablesPaise),
              isHighlight: data.totalOutstandingPayablesPaise > 0,
            ),
            _MetricItem(
              'Partner Personally Disbursed',
              CurrencyFormatter.formatPaise(data.totalPartnerPaidExpensesPaise),
            ),
          ]),
        ],
      ),
    );

    return pdf.save();
  }

  // ---------------------------------------------------------------------------
  // 6. PARTNER FINANCIAL STATEMENT PDF
  // ---------------------------------------------------------------------------
  Future<Uint8List> generatePartnerFinancialStatementPdf(
    PartnerFinancialStatementData data,
  ) async {
    final pdf = await _createDocument();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(32),
        header: (context) => _buildHeader(
          'PARTNER FINANCIAL STATEMENTS',
          data.fair.name,
          data.fair.location,
          data.generatedAt,
        ),
        footer: (context) => _buildFooter(context),
        build: (context) => [
          pw.SizedBox(height: 12),
          pw.TableHelper.fromTextArray(
            headers: [
              'Partner',
              'Cash Equity',
              'Non-Cash Asset',
              'Capital Return',
              'Loan Given',
              'Loan Repaid',
              'Loan Debt',
              'Personal Exp.',
              'Reimbursed',
              'Due Reimb.',
              'Profit Share',
              'Drawings (-)',
              'Net Balance',
            ],
            data: data.rows
                .map(
                  (r) => [
                    r.partnerName,
                    CurrencyFormatter.formatPaise(r.cashInvestmentPaise),
                    CurrencyFormatter.formatPaise(r.nonCashContributionPaise),
                    CurrencyFormatter.formatPaise(r.capitalReturnPaise),
                    CurrencyFormatter.formatPaise(r.partnerLoanAdvancesPaise),
                    CurrencyFormatter.formatPaise(
                      r.loanRepaymentsReceivedPaise,
                    ),
                    CurrencyFormatter.formatPaise(r.outstandingLoanDebtPaise),
                    CurrencyFormatter.formatPaise(r.personalExpensesPaidPaise),
                    CurrencyFormatter.formatPaise(
                      r.reimbursementsReceivedPaise,
                    ),
                    CurrencyFormatter.formatPaise(
                      r.outstandingReimbursementsPaise,
                    ),
                    CurrencyFormatter.formatPaise(r.profitSharePaise),
                    CurrencyFormatter.formatPaise(r.previousDrawingsPaise),
                    CurrencyFormatter.formatPaise(r.netBalancePaise),
                  ],
                )
                .toList(),
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 8,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(color: _primaryColor),
            cellStyle: const pw.TextStyle(fontSize: 7, color: _textDark),
            cellAlignment: pw.Alignment.centerRight,
            cellAlignments: {0: pw.Alignment.centerLeft},
            oddRowDecoration: const pw.BoxDecoration(color: _bgLight),
          ),
          pw.SizedBox(height: 12),
          _buildMetricsGrid([
            _MetricItem(
              'Total Cash Investments',
              CurrencyFormatter.formatPaise(data.totalInvestmentsPaise),
            ),
            _MetricItem(
              'Non-Cash Assets',
              CurrencyFormatter.formatPaise(data.totalNonCashPaise),
            ),
            _MetricItem(
              'Outstanding Partner Loans',
              CurrencyFormatter.formatPaise(data.totalLoansOutstandingPaise),
            ),
            _MetricItem(
              'Pending Reimbursements',
              CurrencyFormatter.formatPaise(
                data.totalReimbursementsOutstandingPaise,
              ),
            ),
            _MetricItem(
              'Total Net Payable to Partners',
              CurrencyFormatter.formatPaise(
                data.totalNetPayableToPartnersPaise,
              ),
              isBold: true,
              isHighlight: true,
            ),
          ]),
        ],
      ),
    );

    return pdf.save();
  }

  // ---------------------------------------------------------------------------
  // 7. PARTNER SETTLEMENT REPORT PDF
  // ---------------------------------------------------------------------------
  Future<Uint8List> generatePartnerSettlementPdf(
    PartnerSettlementReportData data,
  ) async {
    final pdf = await _createDocument();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        header: (context) => _buildHeader(
          'PARTNER PROFIT SETTLEMENT STATEMENT',
          data.fair.name,
          data.fair.location,
          data.generatedAt,
        ),
        footer: (context) => _buildFooter(context),
        build: (context) => [
          pw.SizedBox(height: 12),
          pw.Text(
            'Profit-Sharing Method: ${data.agreement?.method.name.toUpperCase() ?? "EQUAL"}  |  Distributable Profit: ${CurrencyFormatter.formatPaise(data.distributableProfitPaise)}',
            style: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 10,
              color: _primaryColor,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.TableHelper.fromTextArray(
            headers: [
              'Partner',
              'Share %',
              'Profit / Loss',
              'Due Reimb.',
              'Due Loan',
              'Capital Ret.',
              'Drawings (-)',
              'Net Payable',
            ],
            data: data.rows
                .map(
                  (r) => [
                    r.partnerName,
                    '${r.sharePercentage.toStringAsFixed(2)}%',
                    CurrencyFormatter.formatPaise(r.profitOrLossSharePaise),
                    CurrencyFormatter.formatPaise(
                      r.outstandingReimbursementsPaise,
                    ),
                    CurrencyFormatter.formatPaise(r.outstandingLoanPaise),
                    CurrencyFormatter.formatPaise(r.agreedCapitalReturnPaise),
                    CurrencyFormatter.formatPaise(r.previousDrawingsPaise),
                    CurrencyFormatter.formatPaise(r.netPayablePaise),
                  ],
                )
                .toList(),
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 9,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(color: _primaryColor),
            cellStyle: const pw.TextStyle(fontSize: 8, color: _textDark),
            cellAlignment: pw.Alignment.centerRight,
            cellAlignments: {0: pw.Alignment.centerLeft},
            oddRowDecoration: const pw.BoxDecoration(color: _bgLight),
          ),
          pw.SizedBox(height: 16),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: _borderLight),
              color: _bgLight,
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'TOTAL SETTLEMENT LIABILITIES:',
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 10,
                    color: _primaryColor,
                  ),
                ),
                pw.Text(
                  CurrencyFormatter.formatPaise(
                    data.totalSettlementPayablePaise,
                  ),
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 11,
                    color: _primaryColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return pdf.save();
  }

  // ---------------------------------------------------------------------------
  // 8. DAILY CASH AND UPI RECONCILIATION REPORT PDF
  // ---------------------------------------------------------------------------
  Future<Uint8List> generateDailyCashReconciliationPdf(
    DailyCashReconciliationReportData data,
  ) async {
    final pdf = await _createDocument();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(32),
        header: (context) => _buildHeader(
          'DAILY CASH & UPI RECONCILIATION AUDIT',
          data.fair.name,
          data.fair.location,
          data.generatedAt,
        ),
        footer: (context) => _buildFooter(context),
        build: (context) => [
          pw.SizedBox(height: 12),
          pw.TableHelper.fromTextArray(
            headers: [
              'Date',
              'Opening Float',
              'Cash Sales',
              'Refunds',
              'Cash Exp.',
              'Contributions',
              'Withdrawals',
              'Expected Cash',
              'Actual Cash',
              'Discrepancy',
              'UPI Sales',
              'UPI Settled',
              'Auditor',
            ],
            data: data.rows
                .map(
                  (r) => [
                    _dateOnlyFormat.format(r.date),
                    CurrencyFormatter.formatPaise(r.openingFloatPaise),
                    CurrencyFormatter.formatPaise(r.cashSalesPaise),
                    CurrencyFormatter.formatPaise(r.cashRefundsPaise),
                    CurrencyFormatter.formatPaise(r.cashExpensesPaise),
                    CurrencyFormatter.formatPaise(r.partnerContributionsPaise),
                    CurrencyFormatter.formatPaise(r.withdrawalsPaise),
                    CurrencyFormatter.formatPaise(r.expectedClosingCashPaise),
                    CurrencyFormatter.formatPaise(r.actualPhysicalCashPaise),
                    CurrencyFormatter.formatPaise(r.cashDiscrepancyPaise),
                    CurrencyFormatter.formatPaise(r.upiSalesPaise),
                    CurrencyFormatter.formatPaise(r.upiSettledPaise),
                    r.reconciledByUserId,
                  ],
                )
                .toList(),
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 8,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(color: _primaryColor),
            cellStyle: const pw.TextStyle(fontSize: 7, color: _textDark),
            cellAlignment: pw.Alignment.centerRight,
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              12: pw.Alignment.centerLeft,
            },
            oddRowDecoration: const pw.BoxDecoration(color: _bgLight),
          ),
          pw.SizedBox(height: 12),
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: _borderLight),
              color: _bgLight,
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'AUDIT CONCLUSION:',
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 9,
                    color: _primaryColor,
                  ),
                ),
                pw.Text(
                  'Cumulative Drawer Discrepancy: ${CurrencyFormatter.formatPaise(data.totalDiscrepancyPaise)}',
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 9,
                    color: data.totalDiscrepancyPaise == 0
                        ? _successGreen
                        : _dangerRed,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return pdf.save();
  }

  // ---------------------------------------------------------------------------
  // 9. FINAL FAIR CLOSING REPORT PDF
  // ---------------------------------------------------------------------------
  Future<Uint8List> generateFairClosingPdf(FairClosingReportData data) async {
    final pdf = await _createDocument();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        header: (context) => _buildHeader(
          'FINAL FAIR CLOSING AUDIT STATEMENT',
          data.fair.name,
          data.fair.location,
          data.snapshot.closedAt,
        ),
        footer: (context) => _buildFooter(context),
        build: (context) => [
          pw.SizedBox(height: 10),
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              color: _bgLight,
              border: pw.Border.all(color: _accentColor),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Snapshot ID: ${data.snapshot.id.substring(0, 8).toUpperCase()}  |  Closed By: ${data.snapshot.closedByUserId}',
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 9,
                    color: _primaryColor,
                  ),
                ),
                pw.Text(
                  'Status: ${data.snapshot.isReopened ? "REOPENED REVISION" : "IMMUTABLE FINAL"}',
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 9,
                    color: data.snapshot.isReopened
                        ? _dangerRed
                        : _successGreen,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 12),
          pw.Text(
            'Final Partner Settlement Summary',
            style: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 11,
              color: _primaryColor,
            ),
          ),
          pw.Divider(color: _accentColor, thickness: 1),
          pw.TableHelper.fromTextArray(
            headers: [
              'Partner',
              'Profit Share',
              'Due Reimb.',
              'Due Loan',
              'Capital Ret.',
              'Net Payable',
            ],
            data: data.partnerSettlements
                .map(
                  (s) => [
                    s.partnerName,
                    CurrencyFormatter.formatPaise(s.profitSharePaise),
                    CurrencyFormatter.formatPaise(
                      s.outstandingReimbursementPaise,
                    ),
                    CurrencyFormatter.formatPaise(s.outstandingLoanPaise),
                    CurrencyFormatter.formatPaise(s.capitalReturnedPaise),
                    CurrencyFormatter.formatPaise(s.netPayablePaise),
                  ],
                )
                .toList(),
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 9,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(color: _primaryColor),
            cellStyle: const pw.TextStyle(fontSize: 8, color: _textDark),
            cellAlignment: pw.Alignment.centerRight,
            cellAlignments: {0: pw.Alignment.centerLeft},
            oddRowDecoration: const pw.BoxDecoration(color: _bgLight),
          ),
          pw.SizedBox(height: 20),
          pw.Text(
            'Closing Approvals & Statutory Signatures',
            style: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 11,
              color: _primaryColor,
            ),
          ),
          pw.Divider(color: _borderLight, thickness: 1),
          pw.SizedBox(height: 24),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              _buildSignatureLine('Managing Partner / Fair Director'),
              _buildSignatureLine('Lead Auditor / Accountant'),
              _buildSignatureLine('Counter Lead Cashier'),
            ],
          ),
        ],
      ),
    );

    return pdf.save();
  }

  // ---------------------------------------------------------------------------
  // 10. SALES COUNTER RECEIPT PDF
  // ---------------------------------------------------------------------------
  Future<Uint8List> generateSalesReceiptPdf(ReceiptReportData data) async {
    final pdf = await _createDocument();

    // Standard 80mm roll width: 80mm = ~226 pt. Receipt height is dynamic or compact A6.
    pdf.addPage(
      pw.Page(
        pageFormat: const PdfPageFormat(226, 600, marginAll: 12),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Text(
              data.businessName,
              style: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 13,
                color: _primaryColor,
              ),
            ),
            pw.Text(
              data.fair.name,
              style: const pw.TextStyle(fontSize: 9, color: _textDark),
            ),
            pw.Text(
              data.fair.location,
              style: const pw.TextStyle(fontSize: 8, color: _textMuted),
            ),
            if (data.isDuplicateCopy) ...[
              pw.SizedBox(height: 4),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 2,
                ),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: _dangerRed),
                ),
                child: pw.Text(
                  '*** DUPLICATE COPY ***',
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 8,
                    color: _dangerRed,
                  ),
                ),
              ),
            ],
            pw.Divider(color: _borderLight, thickness: 0.5),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Receipt: ${data.receipt.receiptNumber}',
                  style: const pw.TextStyle(fontSize: 8, color: _textDark),
                ),
                pw.Text(
                  _dateFormat.format(data.receipt.createdAt),
                  style: const pw.TextStyle(fontSize: 7, color: _textMuted),
                ),
              ],
            ),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Cashier: ${data.cashierName}',
                  style: const pw.TextStyle(fontSize: 8, color: _textDark),
                ),
                if (data.customerName != null)
                  pw.Text(
                    'Cust: ${data.customerName}',
                    style: const pw.TextStyle(fontSize: 8, color: _textDark),
                  ),
              ],
            ),
            pw.Divider(color: _borderLight, thickness: 0.5),
            pw.SizedBox(height: 4),
            ...data.receipt.items.map(
              (item) => pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 4),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            item.bookTitle,
                            style: pw.TextStyle(
                              fontWeight: pw.FontWeight.bold,
                              fontSize: 8,
                            ),
                          ),
                          pw.Text(
                            '${item.quantity} x ${CurrencyFormatter.formatPaise(item.unitSellingPricePaise)}',
                            style: const pw.TextStyle(
                              fontSize: 7,
                              color: _textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    pw.Text(
                      CurrencyFormatter.formatPaise(item.lineTotalPaise),
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 8,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            pw.Divider(color: _borderLight, thickness: 0.5),
            _buildReceiptRow(
              'Subtotal',
              CurrencyFormatter.formatPaise(data.receipt.subtotalAmountPaise),
            ),
            if (data.receipt.discountAmountPaise > 0)
              _buildReceiptRow(
                'Discount',
                '-${CurrencyFormatter.formatPaise(data.receipt.discountAmountPaise)}',
              ),
            pw.Divider(color: _primaryColor, thickness: 1),
            _buildReceiptRow(
              'TOTAL PAYABLE',
              CurrencyFormatter.formatPaise(data.receipt.totalAmountPaise),
              isBold: true,
              fontSize: 10,
            ),
            pw.Divider(color: _borderLight, thickness: 0.5),
            if (data.receipt.tenderedAmountPaise != null)
              _buildReceiptRow(
                'Cash Tendered',
                CurrencyFormatter.formatPaise(
                  data.receipt.tenderedAmountPaise!,
                ),
              ),
            if (data.receipt.changeAmountPaise != null)
              _buildReceiptRow(
                'Change Returned',
                CurrencyFormatter.formatPaise(data.receipt.changeAmountPaise!),
              ),
            pw.SizedBox(height: 12),
            pw.Text(
              'Thank you for visiting!',
              style: pw.TextStyle(fontSize: 8, color: _textDark),
            ),
            pw.Text(
              'Books nourish the mind and soul.',
              style: pw.TextStyle(
                fontSize: 7,
                fontStyle: pw.FontStyle.italic,
                color: _textMuted,
              ),
            ),
          ],
        ),
      ),
    );

    return pdf.save();
  }

  // ---------------------------------------------------------------------------
  // 11. CUSTOMER RETURN & REFUND RECEIPT PDF
  // ---------------------------------------------------------------------------
  Future<Uint8List> generateReturnRefundReceiptPdf(
    ReceiptReportData data,
  ) async {
    final pdf = await _createDocument();

    pdf.addPage(
      pw.Page(
        pageFormat: const PdfPageFormat(226, 500, marginAll: 12),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Text(
              data.businessName,
              style: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 13,
                color: _dangerRed,
              ),
            ),
            pw.Text(
              'CUSTOMER RETURN CREDIT NOTE',
              style: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 9,
                color: _dangerRed,
              ),
            ),
            pw.Text(
              data.fair.name,
              style: const pw.TextStyle(fontSize: 8, color: _textDark),
            ),
            pw.Divider(color: _borderLight, thickness: 0.5),
            _buildReceiptRow(
              'Credit Note:',
              'CR-${data.receipt.receiptNumber}',
            ),
            _buildReceiptRow('Original Sale:', data.receipt.receiptNumber),
            _buildReceiptRow(
              'Date & Time:',
              _dateFormat.format(DateTime.now()),
            ),
            _buildReceiptRow('Cashier:', data.cashierName),
            pw.Divider(color: _borderLight, thickness: 0.5),
            pw.SizedBox(height: 4),
            pw.Text(
              'Returned Items:',
              style: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 8,
                color: _textDark,
              ),
            ),
            pw.SizedBox(height: 4),
            ...data.receipt.items
                .where((i) => i.returnedQuantity > 0)
                .map(
                  (item) => pw.Padding(
                    padding: const pw.EdgeInsets.only(bottom: 3),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Expanded(
                          child: pw.Text(
                            '${item.returnedQuantity}x ${item.bookTitle}',
                            style: const pw.TextStyle(fontSize: 8),
                          ),
                        ),
                        pw.Text(
                          '-${CurrencyFormatter.formatPaise(item.returnedQuantity * item.unitSellingPricePaise)}',
                          style: pw.TextStyle(
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 8,
                            color: _dangerRed,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            pw.Divider(color: _dangerRed, thickness: 1),
            _buildReceiptRow(
              'TOTAL REFUND PAID',
              CurrencyFormatter.formatPaise(data.receipt.refundedAmountPaise),
              isBold: true,
              fontSize: 10,
            ),
            pw.Divider(color: _borderLight, thickness: 0.5),
            pw.SizedBox(height: 8),
            pw.Text(
              'Refund processed via Cash / POS Reversal.',
              style: const pw.TextStyle(fontSize: 7, color: _textMuted),
            ),
          ],
        ),
      ),
    );

    return pdf.save();
  }

  // ---------------------------------------------------------------------------
  // REUSABLE PDF BUILDER HELPERS
  // ---------------------------------------------------------------------------
  pw.Widget _buildHeader(
    String title,
    String fairName,
    String location,
    DateTime timestamp,
  ) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 8),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: _primaryColor, width: 2),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                businessName.toUpperCase(),
                style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 13,
                  color: _primaryColor,
                ),
              ),
              pw.Text(
                brandSubtitle,
                style: const pw.TextStyle(fontSize: 8, color: _textMuted),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                title,
                style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 12,
                  color: _secondaryColor,
                ),
              ),
            ],
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                fairName,
                style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 10,
                  color: _textDark,
                ),
              ),
              pw.Text(
                location,
                style: const pw.TextStyle(fontSize: 8, color: _textMuted),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                'Generated: ${_dateFormat.format(timestamp)}',
                style: const pw.TextStyle(fontSize: 7, color: _textMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }

  pw.Widget _buildFooter(pw.Context context) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(top: 8),
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: _borderLight, width: 0.5)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            '$businessName • Confidential Financial Document',
            style: const pw.TextStyle(fontSize: 7, color: _textMuted),
          ),
          pw.Text(
            'Page ${context.pageNumber} of ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 7, color: _textMuted),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildMetricsGrid(List<_MetricItem> items) {
    return pw.Wrap(
      spacing: 8,
      runSpacing: 8,
      children: items.map((item) {
        return pw.Container(
          width: 160,
          padding: const pw.EdgeInsets.all(8),
          decoration: pw.BoxDecoration(
            color: item.isHighlight ? _bgLight : PdfColors.white,
            border: pw.Border.all(
              color: item.isHighlight ? _primaryColor : _borderLight,
            ),
            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                item.label,
                style: const pw.TextStyle(fontSize: 8, color: _textMuted),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                item.value,
                style: pw.TextStyle(
                  fontWeight: item.isBold
                      ? pw.FontWeight.bold
                      : pw.FontWeight.normal,
                  fontSize: 10,
                  color: item.isNegative
                      ? _dangerRed
                      : item.isSuccess
                      ? _successGreen
                      : item.isHighlight
                      ? _primaryColor
                      : _textDark,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  pw.Widget _buildReceiptRow(
    String label,
    String value, {
    bool isBold = false,
    double fontSize = 8,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
              fontSize: fontSize,
              color: _textDark,
            ),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
              fontSize: fontSize,
              color: _textDark,
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildSignatureLine(String label) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Container(width: 140, height: 1, color: _textDark),
        pw.SizedBox(height: 4),
        pw.Text(
          label,
          style: const pw.TextStyle(fontSize: 8, color: _textMuted),
        ),
      ],
    );
  }
}

class _MetricItem {
  const _MetricItem(
    this.label,
    this.value, {
    this.isBold = false,
    this.isNegative = false,
    this.isHighlight = false,
    this.isSuccess = false,
  });

  final String label;
  final String value;
  final bool isBold;
  final bool isNegative;
  final bool isHighlight;
  final bool isSuccess;
}
