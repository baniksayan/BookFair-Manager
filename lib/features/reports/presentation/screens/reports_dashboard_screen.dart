import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/components/app_card.dart';
import '../../../../core/components/app_dropdown.dart';
import '../../../../core/components/palette_switcher_button.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/responsive_layout.dart';
import '../../../book_fairs/presentation/view_models/book_fair_providers.dart';
import '../../domain/models/report_type.dart';
import '../view_models/reports_providers.dart';

class ReportsDashboardScreen extends ConsumerStatefulWidget {
  const ReportsDashboardScreen({super.key});

  @override
  ConsumerState<ReportsDashboardScreen> createState() =>
      _ReportsDashboardScreenState();
}

class _ReportsDashboardScreenState
    extends ConsumerState<ReportsDashboardScreen> {
  String? _selectedFairId;
  bool _isExporting = false;

  Future<void> _exportCompleteWorkbook() async {
    if (_selectedFairId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select an active Book Fair first'),
        ),
      );
      return;
    }

    setState(() => _isExporting = true);
    try {
      final fairId = _selectedFairId!;
      final aggregator = ref.read(reportDataAggregatorProvider);
      final excelService = ref.read(excelReportServiceProvider);
      final fileService = ref.read(fileExportServiceProvider);

      final performanceData = await aggregator.aggregateFairPerformance(fairId);
      final salesData = await aggregator.aggregateDailySales(fairId);
      final inventoryData = await aggregator.aggregateInventoryValuation(
        fairId,
      );
      final purchaseData = await aggregator.aggregatePurchaseSupplier(fairId);
      final expenseData = await aggregator.aggregateExpenseLiability(fairId);
      final reconData = await aggregator.aggregateDailyCashReconciliation(
        fairId,
      );
      final settlements = await aggregator.aggregatePartnerSettlement(fairId);

      final workbookBytes = await excelService.generateFairFinancialWorkbook(
        performance: performanceData,
        sales: salesData,
        inventory: inventoryData,
        purchases: purchaseData,
        expenses: expenseData,
        cashReconciliation: reconData,
        settlements: settlements,
      );

      final fairName = performanceData.fair.name;
      final fileName =
          '${fairName}_Financial_Workbook_${DateTime.now().millisecondsSinceEpoch}.xlsx';
      final savedPath = await fileService.saveExportBytes(
        bytes: workbookBytes,
        fileName: fileName,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Excel Workbook generated successfully!'),
            action: SnackBarAction(
              label: 'Share',
              onPressed: () => fileService.shareFile(
                filePath: savedPath,
                subject: '$fairName - Full Financial Workbook',
              ),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Workbook export error: $e')));
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _exportPartnerWorkbook() async {
    if (_selectedFairId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select an active Book Fair first'),
        ),
      );
      return;
    }

    setState(() => _isExporting = true);
    try {
      final fairId = _selectedFairId!;
      final aggregator = ref.read(reportDataAggregatorProvider);
      final excelService = ref.read(excelReportServiceProvider);
      final fileService = ref.read(fileExportServiceProvider);

      final partnerData = await aggregator.aggregatePartnerFinancialStatement(
        fairId,
      );
      final settlementData = await aggregator.aggregatePartnerSettlement(
        fairId,
      );

      final workbookBytes = await excelService.generatePartnerWorkbook(
        partnerStatement: partnerData,
        settlements: settlementData,
      );

      final fileName =
          'Partner_Capital_Workbook_${DateTime.now().millisecondsSinceEpoch}.xlsx';
      final savedPath = await fileService.saveExportBytes(
        bytes: workbookBytes,
        fileName: fileName,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'Partner Excel Workbook exported successfully!',
            ),
            action: SnackBarAction(
              label: 'Share',
              onPressed: () => fileService.shareFile(
                filePath: savedPath,
                subject: 'Partner Capital & Settlement Workbook',
              ),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Partner export error: $e')));
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = context.textTheme;
    final fairsAsync = ref.watch(bookFairsStreamProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Financial & Operational Reports'),
        actions: [
          IconButton(
            icon: const Icon(Icons.print_outlined),
            tooltip: 'Thermal Printers',
            onPressed: () => context.pushNamed(RouteNames.thermalPrinters),
          ),
          const PaletteSwitcherButton(compact: true),
          const SizedBox(width: AppSpacing.s8),
        ],
      ),
      body: SafeArea(
        child: ResponsiveContentContainer(
          child: SingleChildScrollView(
            padding: AppSpacing.insetAll16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Fair selector
                fairsAsync.when(
                  data: (fairs) {
                    if (fairs.isEmpty) return const SizedBox.shrink();
                    final items = [
                      const AppDropdownItem<String?>(
                        value: null,
                        label: 'All Fairs (Global Aggregate)',
                        child: Text('All Fairs (Global Aggregate)'),
                      ),
                      ...fairs.map(
                        (f) => AppDropdownItem<String?>(
                          value: f.id,
                          label: f.name,
                          child: Text(f.name),
                        ),
                      ),
                    ];
                    return AppDropdown<String?>(
                      label: 'Target Book Fair',
                      value: _selectedFairId,
                      items: items,
                      onChanged: (val) => setState(() => _selectedFairId = val),
                    );
                  },
                  loading: () => const LinearProgressIndicator(),
                  error: (_, _) => const SizedBox.shrink(),
                ),

                const SizedBox(height: AppSpacing.s16),

                // Quick Export Action Cards
                Row(
                  children: [
                    Expanded(
                      child: _QuickActionCard(
                        icon: Icons.table_chart_rounded,
                        title: 'Fair Workbook',
                        subtitle: '8-Sheet Full Excel',
                        color: Colors.green.shade700,
                        isLoading: _isExporting,
                        onTap: _exportCompleteWorkbook,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s12),
                    Expanded(
                      child: _QuickActionCard(
                        icon: Icons.people_alt_rounded,
                        title: 'Partner Workbook',
                        subtitle: 'Capital & Settlement .xlsx',
                        color: Colors.teal.shade700,
                        isLoading: _isExporting,
                        onTap: _exportPartnerWorkbook,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s12),
                    Expanded(
                      child: _QuickActionCard(
                        icon: Icons.receipt_long_rounded,
                        title: 'Thermal POS',
                        subtitle: 'ESC/POS 58/80mm',
                        color: Colors.deepPurple.shade600,
                        isLoading: false,
                        onTap: () =>
                            context.pushNamed(RouteNames.thermalPrinters),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: AppSpacing.s24),

                Text(
                  'Available Reports',
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: AppSpacing.s4),
                Text(
                  'Select a report to preview data, filter parameters, and export to PDF, Excel, CSV, or WhatsApp text format.',
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),

                const SizedBox(height: AppSpacing.s16),

                // Centralized Reports Grid / List
                ...ReportType.values
                    .where(
                      (t) =>
                          t != ReportType.salesReceipt &&
                          t != ReportType.returnRefundReceipt,
                    )
                    .map(
                      (reportType) => _ReportCard(
                        reportType: reportType,
                        onTap: () {
                          context.pushNamed(
                            RouteNames.reportPreview,
                            extra: {
                              'reportType': reportType,
                              'fairId': _selectedFairId,
                            },
                          );
                        },
                      ),
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.isLoading,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final bool isLoading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: isLoading ? null : onTap,
      borderRadius: AppRadius.brMedium,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: AppRadius.brMedium,
          border: Border.all(color: color.withValues(alpha: 0.3), width: 1.2),
        ),
        child: Column(
          children: [
            if (isLoading)
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              Icon(icon, color: color, size: 26),
            const SizedBox(height: 6),
            Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: color,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 9,
                color: color.withValues(alpha: 0.8),
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.reportType, required this.onTap});

  final ReportType reportType;
  final VoidCallback onTap;

  IconData _getIcon(ReportType type) {
    switch (type) {
      case ReportType.fairPerformance:
        return Icons.auto_graph_rounded;
      case ReportType.dailySales:
        return Icons.point_of_sale_rounded;
      case ReportType.inventoryValuation:
        return Icons.inventory_2_outlined;
      case ReportType.purchaseSupplier:
        return Icons.local_shipping_outlined;
      case ReportType.expenseLiability:
        return Icons.account_balance_wallet_outlined;
      case ReportType.partnerFinancialStatement:
        return Icons.badge_outlined;
      case ReportType.partnerSettlement:
        return Icons.handshake_outlined;
      case ReportType.dailyCashReconciliation:
        return Icons.price_check_rounded;
      case ReportType.fairClosing:
        return Icons.lock_clock_outlined;
      default:
        return Icons.description_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = context.textTheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s12),
      child: AppCard(
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadius.brMedium,
          child: Padding(
            padding: AppSpacing.insetAll16,
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(alpha: 0.1),
                    borderRadius: AppRadius.brSmall,
                  ),
                  child: Icon(
                    _getIcon(reportType),
                    color: colors.primary,
                    size: 24,
                  ),
                ),
                const SizedBox(width: AppSpacing.s16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        reportType.displayName,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        reportType.description,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Row(
                        children: [
                          _FormatChip(label: 'PDF'),
                          SizedBox(width: 4),
                          _FormatChip(label: 'Excel'),
                          SizedBox(width: 4),
                          _FormatChip(label: 'CSV'),
                          SizedBox(width: 4),
                          _FormatChip(label: 'TXT'),
                        ],
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 16,
                  color: colors.textSecondary.withValues(alpha: 0.5),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FormatChip extends StatelessWidget {
  const _FormatChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: colors.surfaceSecondary,
        borderRadius: AppRadius.brSmall,
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.bold,
          color: colors.textSecondary,
        ),
      ),
    );
  }
}
