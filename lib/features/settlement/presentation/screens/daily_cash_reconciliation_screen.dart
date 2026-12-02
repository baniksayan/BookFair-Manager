import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/components/app_badge.dart';
import '../../../../core/components/app_button.dart';
import '../../../../core/components/app_card.dart';
import '../../../../core/components/app_snackbar.dart';
import '../../../../core/components/palette_switcher_button.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/responsive_layout.dart';
import '../../../accounting/presentation/view_models/accounting_providers.dart';
import '../../domain/entities/daily_cash_reconciliation.dart';
import '../view_models/settlement_providers.dart';

/// Screen 02: Daily Drawer Cash and Digital Payment Reconciliation Audit Screen.
class DailyCashReconciliationScreen extends ConsumerStatefulWidget {
  const DailyCashReconciliationScreen({super.key, required this.fairId});

  final String fairId;

  @override
  ConsumerState<DailyCashReconciliationScreen> createState() =>
      _DailyCashReconciliationScreenState();
}

class _DailyCashReconciliationScreenState
    extends ConsumerState<DailyCashReconciliationScreen> {
  final _openingFloatController = TextEditingController(text: '0.00');
  final _actualPhysicalCashController = TextEditingController();
  final _cashWithdrawalsController = TextEditingController(text: '0.00');
  final _upiSettledController = TextEditingController();
  final _notesController = TextEditingController();
  bool _isSaving = false;

  @override
  void dispose() {
    _openingFloatController.dispose();
    _actualPhysicalCashController.dispose();
    _cashWithdrawalsController.dispose();
    _upiSettledController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = context.textTheme;
    final metrics = ref.watch(financialMetricsProvider(widget.fairId));
    final historyAsync = ref.watch(
      dailyReconciliationsStreamProvider(widget.fairId),
    );

    final cashSalesPaise = metrics.cashSalesCollectionPaise;
    final cashRefundsPaise = 0; // Cash refunds portion
    final cashExpensesPaise = metrics.paidExpensesPaise; // Cash expenses
    final cashContribPaise = 0;

    final openingFloatPaise =
        ((double.tryParse(_openingFloatController.text) ?? 0.0) * 100).round();
    final withdrawalsPaise =
        ((double.tryParse(_cashWithdrawalsController.text) ?? 0.0) * 100)
            .round();
    final actualPhysicalCashPaise =
        ((double.tryParse(_actualPhysicalCashController.text) ?? 0.0) * 100)
            .round();

    final expectedClosingCashPaise =
        openingFloatPaise +
        cashSalesPaise -
        cashRefundsPaise -
        cashExpensesPaise +
        cashContribPaise -
        withdrawalsPaise;

    final discrepancyPaise = _actualPhysicalCashController.text.isNotEmpty
        ? actualPhysicalCashPaise - expectedClosingCashPaise
        : 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daily Cash & Payment Audit'),
        actions: [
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
                // 1. Audit Entry Form Card
                AppCard(
                  child: Padding(
                    padding: AppSpacing.insetAll16,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Record Daily Drawer Reconciliation',
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s12),
                        TextField(
                          controller: _openingFloatController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Opening Cash Float (₹) *',
                            hintText: 'e.g. 2000.00',
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(height: AppSpacing.s12),
                        Container(
                          padding: AppSpacing.insetAll12,
                          decoration: BoxDecoration(
                            color: colors.surfaceSecondary.withValues(
                              alpha: 0.4,
                            ),
                            borderRadius: BorderRadius.circular(
                              AppRadius.medium,
                            ),
                          ),
                          child: Column(
                            children: [
                              _buildRow(
                                'Recorded Cash Sales (+)',
                                cashSalesPaise,
                                colors.primary,
                              ),
                              _buildRow(
                                'Recorded Cash Expenses (-)',
                                cashExpensesPaise,
                                colors.error,
                              ),
                              _buildRow(
                                'Cash Withdrawals / Drops (-)',
                                withdrawalsPaise,
                                colors.error,
                              ),
                              const Divider(),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Expected Closing Cash',
                                    style: textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    CurrencyFormatter.formatPaise(
                                      expectedClosingCashPaise,
                                    ),
                                    style: textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: colors.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s16),
                        TextField(
                          controller: _actualPhysicalCashController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Actual Physical Cash Counted (₹) *',
                            hintText: 'e.g. 7800.00',
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                        if (_actualPhysicalCashController.text.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.s12),
                          Container(
                            padding: AppSpacing.insetAll12,
                            decoration: BoxDecoration(
                              color: discrepancyPaise == 0
                                  ? colors.primary.withValues(alpha: 0.1)
                                  : (discrepancyPaise > 0
                                        ? colors.success.withValues(alpha: 0.1)
                                        : colors.error.withValues(alpha: 0.1)),
                              borderRadius: BorderRadius.circular(
                                AppRadius.medium,
                              ),
                              border: Border.all(
                                color: discrepancyPaise == 0
                                    ? colors.primary
                                    : (discrepancyPaise > 0
                                          ? colors.success
                                          : colors.error),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  discrepancyPaise == 0
                                      ? 'Drawer is Balanced'
                                      : (discrepancyPaise > 0
                                            ? 'Cash Drawer Surplus'
                                            : 'Cash Drawer Shortage'),
                                  style: textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  '${discrepancyPaise > 0 ? '+' : ''}${CurrencyFormatter.formatPaise(discrepancyPaise)}',
                                  style: textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: discrepancyPaise == 0
                                        ? colors.primary
                                        : (discrepancyPaise > 0
                                              ? colors.success
                                              : colors.error),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.s16),
                        TextField(
                          controller: _upiSettledController,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'Actual UPI Settlement Received (₹)',
                            hintText:
                                'POS Recorded: ₹${(metrics.upiSalesCollectionPaise / 100).toStringAsFixed(2)}',
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s16),
                        TextField(
                          controller: _notesController,
                          decoration: const InputDecoration(
                            labelText: 'Reconciliation Notes / Reason',
                            hintText: 'e.g. Minor change discrepancy at stall',
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s20),
                        AppButton(
                          text: 'Save & Commit Reconciliation',
                          isLoading: _isSaving,
                          onPressed: _saveReconciliation,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: AppSpacing.s24),

                // 2. Reconciliation Audit History
                Text(
                  'Reconciliation Audit Trail',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: AppSpacing.s12),
                historyAsync.when(
                  data: (history) {
                    if (history.isEmpty) {
                      return AppCard(
                        child: Padding(
                          padding: AppSpacing.insetAll16,
                          child: Text(
                            'No reconciliations recorded yet.',
                            style: textTheme.bodyMedium,
                          ),
                        ),
                      );
                    }
                    return Column(
                      children: history
                          .map((r) => _buildHistoryCard(context, r))
                          .toList(),
                    );
                  },
                  loading: () => const LinearProgressIndicator(),
                  error: (e, _) => Text('Error: $e'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRow(String label, int amountPaise, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: context.textTheme.bodySmall),
          Text(
            CurrencyFormatter.formatPaise(amountPaise),
            style: context.textTheme.bodySmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryCard(BuildContext context, DailyCashReconciliation r) {
    final colors = context.colors;
    final textTheme = context.textTheme;
    final isBalanced = r.status == CashReconciliationStatus.balanced;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s12),
      child: AppCard(
        child: Padding(
          padding: AppSpacing.insetAll12,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${r.reconciliationDate.day}/${r.reconciliationDate.month}/${r.reconciliationDate.year}',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  AppBadge(
                    label: r.status.displayName,
                    variant: isBalanced
                        ? AppBadgeVariant.neutral
                        : (r.status == CashReconciliationStatus.surplus
                              ? AppBadgeVariant.success
                              : AppBadgeVariant.error),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Expected: ${CurrencyFormatter.formatPaise(r.expectedClosingCashPaise)}',
                    style: textTheme.bodySmall,
                  ),
                  Text(
                    'Actual: ${CurrencyFormatter.formatPaise(r.actualPhysicalCashPaise)}',
                    style: textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              if (r.discrepancyPaise != 0)
                Padding(
                  padding: const EdgeInsets.only(top: 4.0),
                  child: Text(
                    'Discrepancy: ${r.discrepancyPaise > 0 ? '+' : ''}${CurrencyFormatter.formatPaise(r.discrepancyPaise)}',
                    style: textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: r.discrepancyPaise > 0
                          ? colors.success
                          : colors.error,
                    ),
                  ),
                ),
              if (r.notes.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  r.notes,
                  style: textTheme.labelSmall?.copyWith(
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _saveReconciliation() async {
    final actualRupees = double.tryParse(_actualPhysicalCashController.text);
    if (actualRupees == null) {
      AppSnackbar.showError(
        context,
        'Please enter the actual physical cash counted.',
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final metrics = ref.read(financialMetricsProvider(widget.fairId));
      final openingFloatPaise =
          ((double.tryParse(_openingFloatController.text) ?? 0.0) * 100)
              .round();
      final withdrawalsPaise =
          ((double.tryParse(_cashWithdrawalsController.text) ?? 0.0) * 100)
              .round();
      final actualPhysicalCashPaise = (actualRupees * 100).round();
      final upiSettledPaise =
          ((double.tryParse(_upiSettledController.text) ?? 0.0) * 100).round();

      final rec = DailyCashReconciliation(
        id: const Uuid().v4(),
        fairId: widget.fairId,
        reconciliationDate: DateTime.now(),
        openingFloatPaise: openingFloatPaise,
        cashSalesPaise: metrics.cashSalesCollectionPaise,
        cashRefundsPaise: 0,
        cashExpensesPaise: metrics.paidExpensesPaise,
        cashPartnerContributionsPaise: 0,
        cashWithdrawalsPaise: withdrawalsPaise,
        actualPhysicalCashPaise: actualPhysicalCashPaise,
        upiSalesPaise: metrics.upiSalesCollectionPaise,
        upiSettledPaise: upiSettledPaise > 0
            ? upiSettledPaise
            : metrics.upiSalesCollectionPaise,
        reconciledByUserId: 'manager',
        notes: _notesController.text.trim(),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      await ref
          .read(settlementRepositoryProvider)
          .recordDailyReconciliation(rec);
      if (mounted) {
        AppSnackbar.showSuccess(
          context,
          'Daily cash reconciliation recorded successfully.',
        );
        _actualPhysicalCashController.clear();
        _upiSettledController.clear();
        _notesController.clear();
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.showError(context, 'Error saving reconciliation: $e');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}
