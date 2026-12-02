import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/components/app_badge.dart';
import '../../../../core/components/app_button.dart';
import '../../../../core/components/app_card.dart';
import '../../../../core/components/app_dropdown.dart';
import '../../../../core/components/app_snackbar.dart';
import '../../../../core/components/palette_switcher_button.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/responsive_layout.dart';
import '../../../accounting/presentation/view_models/accounting_providers.dart';
import '../../../book_fairs/presentation/view_models/book_fair_providers.dart';
import '../../../cashbook/presentation/view_models/cashbook_providers.dart';
import '../../domain/entities/partner_settlement.dart';
import '../view_models/settlement_providers.dart';

/// Screen 01: Comprehensive Partner Settlement & Fair Closing Dashboard.
class FairSettlementDashboardScreen extends ConsumerStatefulWidget {
  const FairSettlementDashboardScreen({super.key});

  @override
  ConsumerState<FairSettlementDashboardScreen> createState() =>
      _FairSettlementDashboardScreenState();
}

class _FairSettlementDashboardScreenState
    extends ConsumerState<FairSettlementDashboardScreen> {
  String? _selectedFairId;

  @override
  Widget build(BuildContext context) {
    final textTheme = context.textTheme;

    final fairsAsync = ref.watch(bookFairsStreamProvider);
    final fairId = _selectedFairId;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Partner Settlement & Closing'),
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
                // 1. Fair Selector Dropdown
                fairsAsync.when(
                  data: (fairs) {
                    if (fairs.isEmpty) {
                      return AppCard(
                        child: Padding(
                          padding: AppSpacing.insetAll16,
                          child: Text(
                            'No book fairs found. Create a fair first.',
                            style: textTheme.bodyMedium,
                          ),
                        ),
                      );
                    }

                    _selectedFairId ??= fairs.first.id;
                    final currentFairId = _selectedFairId!;

                    return AppDropdown<String>(
                      label: 'Select Book Fair',
                      value: currentFairId,
                      items: fairs
                          .map(
                            (f) => AppDropdownItem<String>(
                              value: f.id,
                              subtitle:
                                  '${f.location} • ${f.status.displayName}',
                              iconData: Icons.storefront,
                              child: Text(f.name),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedFairId = val);
                      },
                    );
                  },
                  loading: () => const LinearProgressIndicator(),
                  error: (e, _) => Text('Error loading fairs: $e'),
                ),

                const SizedBox(height: AppSpacing.s16),

                if (fairId != null) ...[
                  // 2. Operational Closing Status Banner
                  _buildOperationalStatusCard(context, fairId),

                  const SizedBox(height: AppSpacing.s16),

                  // 3. Quick Action Hub
                  _buildQuickActionHub(context, fairId),

                  const SizedBox(height: AppSpacing.s20),

                  // 4. Fair Performance & Distributable Profit Summary
                  _buildFinancialPerformanceSection(context, fairId),

                  const SizedBox(height: AppSpacing.s20),

                  // 5. Individual Partner Settlement Breakdown
                  _buildPartnerSettlementSection(context, fairId),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOperationalStatusCard(BuildContext context, String fairId) {
    final colors = context.colors;
    final textTheme = context.textTheme;
    final snapshotAsync = ref.watch(fairClosingSnapshotProvider(fairId));

    return snapshotAsync.when(
      data: (snapshot) {
        final isClosed = snapshot != null && !snapshot.isReopened;

        return AppCard(
          backgroundColor: isClosed
              ? colors.error.withValues(alpha: 0.08)
              : colors.primary.withValues(alpha: 0.08),
          child: Padding(
            padding: AppSpacing.insetAll16,
            child: Row(
              children: [
                Icon(
                  isClosed ? Icons.lock_outline : Icons.lock_open_outlined,
                  color: isClosed ? colors.error : colors.primary,
                  size: 32,
                ),
                const SizedBox(width: AppSpacing.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isClosed
                            ? 'Book Fair is Financially Closed'
                            : 'Book Fair is Active & Open',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: isClosed ? colors.error : colors.primary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.s4),
                      Text(
                        isClosed
                            ? 'Closed on ${snapshot.closedAt.day}/${snapshot.closedAt.month}/${snapshot.closedAt.year}. Transactions are locked.'
                            : 'Active fair transactions permitted. Ready for audit & settlement.',
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isClosed)
                  AppButton(
                    text: 'Reopen',
                    variant: AppButtonVariant.outlined,
                    size: AppButtonSize.small,
                    onPressed: () => _showReopenDialog(context, fairId),
                  )
                else
                  AppButton(
                    text: 'Close Fair',
                    variant: AppButtonVariant.primary,
                    size: AppButtonSize.small,
                    onPressed: () => context.pushNamed(
                      RouteNames.fairClosingWizard,
                      extra: fairId,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
    );
  }

  Widget _buildQuickActionHub(BuildContext context, String fairId) {
    final provisionalAsync = ref.watch(
      provisionalSaleItemsStreamProvider(fairId),
    );
    final unresolvedCount = provisionalAsync.asData?.value.length ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Settlement & Operational Modules',
          style: context.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: AppSpacing.s12),
        Wrap(
          spacing: AppSpacing.s12,
          runSpacing: AppSpacing.s12,
          children: [
            _buildActionChip(
              context,
              icon: Icons.payments_outlined,
              label: 'Daily Cash Audit',
              onTap: () => context.pushNamed(
                RouteNames.dailyCashReconciliation,
                extra: fairId,
              ),
            ),
            _buildActionChip(
              context,
              icon: Icons.pie_chart_outline,
              label: 'Profit-Sharing Agreement',
              onTap: () => context.pushNamed(
                RouteNames.profitSharingAgreement,
                extra: fairId,
              ),
            ),
            _buildActionChip(
              context,
              icon: Icons.account_balance_outlined,
              label: 'Partner Loans',
              onTap: () =>
                  context.pushNamed(RouteNames.partnerLoans, extra: fairId),
            ),
            _buildActionChip(
              context,
              icon: Icons.sync_alt_outlined,
              label: 'Carry-Forward Inventory',
              onTap: () => context.pushNamed(
                RouteNames.inventoryCarryForward,
                extra: fairId,
              ),
            ),
            _buildActionChip(
              context,
              icon: Icons.find_replace_outlined,
              label: 'Resolve Provisional Costs',
              badgeCount: unresolvedCount,
              onTap: () => context.pushNamed(
                RouteNames.provisionalCostReconciliation,
                extra: fairId,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildActionChip(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    int badgeCount = 0,
  }) {
    final colors = context.colors;
    final textTheme = context.textTheme;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.medium),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s12,
          vertical: AppSpacing.s10,
        ),
        decoration: BoxDecoration(
          color: colors.surfaceSecondary.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(AppRadius.medium),
          border: Border.all(color: colors.border.withValues(alpha: 0.2)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: colors.primary),
            const SizedBox(width: AppSpacing.s8),
            Text(
              label,
              style: textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            if (badgeCount > 0) ...[
              const SizedBox(width: AppSpacing.s8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: colors.error,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$badgeCount',
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.cFFFFFF,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFinancialPerformanceSection(
    BuildContext context,
    String fairId,
  ) {
    final metrics = ref.watch(financialMetricsProvider(fairId));
    final colors = context.colors;
    final textTheme = context.textTheme;

    return AppCard(
      child: Padding(
        padding: AppSpacing.insetAll16,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Fair Performance & Profit Summary',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: AppSpacing.s12),
            Wrap(
              spacing: AppSpacing.s16,
              runSpacing: AppSpacing.s12,
              children: [
                _buildMetricTile(
                  context,
                  label: 'Net Sales Revenue',
                  amountPaise: metrics.netSalesRevenuePaise,
                  color: colors.primary,
                ),
                _buildMetricTile(
                  context,
                  label: 'Verified COGS',
                  amountPaise: metrics.totalCogsPaise,
                  color: colors.textSecondary,
                ),
                _buildMetricTile(
                  context,
                  label: 'Operating Expenses',
                  amountPaise: metrics.totalExpensesPaise,
                  color: colors.error,
                ),
                _buildMetricTile(
                  context,
                  label: 'Operating Net Profit',
                  amountPaise: metrics.netProfitPaise,
                  color: metrics.netProfitPaise >= 0
                      ? colors.primary
                      : colors.error,
                  isBold: true,
                ),
                if (metrics.provisionalCogsPaise > 0)
                  _buildMetricTile(
                    context,
                    label: 'Provisional Reserve Holdback',
                    amountPaise: metrics.provisionalGrossProfitPaise,
                    color: colors.warning,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricTile(
    BuildContext context, {
    required String label,
    required int amountPaise,
    required Color color,
    bool isBold = false,
  }) {
    final textTheme = context.textTheme;
    return SizedBox(
      width: 140,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: textTheme.labelSmall?.copyWith(
              color: context.colors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.s4),
          Text(
            CurrencyFormatter.formatPaise(amountPaise),
            style: textTheme.titleSmall?.copyWith(
              color: color,
              fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPartnerSettlementSection(BuildContext context, String fairId) {
    final settlementsAsync = ref.watch(fairSettlementPreviewProvider(fairId));
    final textTheme = context.textTheme;

    return settlementsAsync.when(
      data: (settlements) {
        if (settlements.isEmpty) {
          return AppCard(
            child: Padding(
              padding: AppSpacing.insetAll16,
              child: Text(
                'No partners assigned to this fair.',
                style: textTheme.bodyMedium,
              ),
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Partner Settlement Statements',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: AppSpacing.s12),
            ...settlements.map((s) => _buildPartnerCard(context, s, fairId)),
          ],
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Text('Error loading settlement: $e'),
    );
  }

  Widget _buildPartnerCard(
    BuildContext context,
    PartnerSettlement settlement,
    String fairId,
  ) {
    final colors = context.colors;
    final textTheme = context.textTheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s12),
      child: AppCard(
        child: Padding(
          padding: AppSpacing.insetAll16,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    settlement.partnerName,
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  AppBadge(
                    label:
                        '${settlement.profitSharePercentage.toStringAsFixed(1)}% Share',
                    variant: AppBadgeVariant.neutral,
                  ),
                ],
              ),
              const Divider(),
              _buildSettlementRow(
                context,
                'Capital Invested',
                settlement.capitalInvestedPaise,
              ),
              if (settlement.nonCashContributionsPaise > 0)
                _buildSettlementRow(
                  context,
                  'Non-Cash Assets',
                  settlement.nonCashContributionsPaise,
                ),
              if (settlement.outstandingLoanPaise > 0)
                _buildSettlementRow(
                  context,
                  'Outstanding Loan Owed',
                  settlement.outstandingLoanPaise,
                  color: colors.warning,
                ),
              _buildSettlementRow(
                context,
                'Reimbursable Expenses Owed',
                settlement.outstandingReimbursementPaise,
                color: settlement.outstandingReimbursementPaise > 0
                    ? colors.error
                    : colors.textPrimary,
              ),
              _buildSettlementRow(
                context,
                'Allocated Profit Share',
                settlement.profitSharePaise,
                color: colors.primary,
                isBold: true,
              ),
              const Divider(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Net Settlement Payable',
                        style: textTheme.labelSmall?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                      Text(
                        CurrencyFormatter.formatPaise(
                          settlement.netPayablePaise,
                        ),
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: colors.primary,
                        ),
                      ),
                    ],
                  ),
                  if (settlement.netPayablePaise > 0)
                    AppButton(
                      text: 'Payout',
                      size: AppButtonSize.small,
                      variant: AppButtonVariant.primary,
                      onPressed: () =>
                          _showPayoutDialog(context, settlement, fairId),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSettlementRow(
    BuildContext context,
    String label,
    int amountPaise, {
    Color? color,
    bool isBold = false,
  }) {
    final textTheme = context.textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: textTheme.bodySmall),
          Text(
            CurrencyFormatter.formatPaise(amountPaise),
            style: textTheme.bodySmall?.copyWith(
              color: color,
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  void _showReopenDialog(BuildContext context, String fairId) {
    final reasonController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Authorize Fair Reopening'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Reopening a closed fair allows new sales and expense transactions. A formal reason is required for audit logs.',
            ),
            const SizedBox(height: AppSpacing.s12),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(
                labelText: 'Reopening Reason *',
                hintText: 'e.g. Late vendor invoice correction',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (reasonController.text.trim().isEmpty) return;
              Navigator.pop(ctx);
              try {
                await ref
                    .read(settlementRepositoryProvider)
                    .reopenFair(
                      fairId: fairId,
                      reopenedByUserId: 'manager',
                      reason: reasonController.text.trim(),
                      clientRequestId: UniqueKey().toString(),
                    );
                ref.invalidate(fairClosingSnapshotProvider(fairId));
                ref.invalidate(fairSettlementPreviewProvider(fairId));
                if (context.mounted) {
                  AppSnackbar.showSuccess(
                    context,
                    'Fair reopened successfully.',
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  AppSnackbar.showError(context, 'Error reopening fair: $e');
                }
              }
            },
            child: const Text('Reopen Fair'),
          ),
        ],
      ),
    );
  }

  void _showPayoutDialog(
    BuildContext context,
    PartnerSettlement settlement,
    String fairId,
  ) {
    final amountController = TextEditingController(
      text: (settlement.netPayablePaise / 100).toStringAsFixed(2),
    );
    final accounts =
        ref.watch(cashbookAccountsStreamProvider(fairId)).asData?.value ?? [];

    if (accounts.isEmpty) {
      AppSnackbar.showError(
        context,
        'No cashbook account found to disburse payout from.',
      );
      return;
    }

    String selectedAccountId = accounts.first.id;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          title: Text('Settlement Payout to ${settlement.partnerName}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Total Net Payable: ${CurrencyFormatter.formatPaise(settlement.netPayablePaise)}',
              ),
              const SizedBox(height: AppSpacing.s12),
              TextField(
                controller: amountController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Payout Amount (₹) *',
                ),
              ),
              const SizedBox(height: AppSpacing.s12),
              DropdownButtonFormField<String>(
                initialValue: selectedAccountId,
                decoration: const InputDecoration(
                  labelText: 'Disburse From Account',
                ),
                items: accounts
                    .map(
                      (a) => DropdownMenuItem(
                        value: a.id,
                        child: Text(
                          '${a.accountName} (${CurrencyFormatter.formatPaise(a.currentBalancePaise)})',
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  if (val != null) {
                    setDialogState(() => selectedAccountId = val);
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final amountRupees =
                    double.tryParse(amountController.text) ?? 0.0;
                final amountPaise = (amountRupees * 100).round();
                if (amountPaise <= 0) return;
                Navigator.pop(ctx);
                try {
                  await ref
                      .read(settlementRepositoryProvider)
                      .payoutProfitDistribution(
                        fairId: fairId,
                        partnerId: settlement.partnerId,
                        amountPaise: amountPaise,
                        sourceAccountId: selectedAccountId,
                        paymentMethod: 'cash',
                        clientRequestId: UniqueKey().toString(),
                        notes: 'Settlement payout to ${settlement.partnerName}',
                      );
                  ref.invalidate(fairSettlementPreviewProvider(fairId));
                  if (context.mounted) {
                    AppSnackbar.showSuccess(
                      context,
                      'Payout of ₹$amountRupees disbursed successfully.',
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    AppSnackbar.showError(context, 'Payout failed: $e');
                  }
                }
              },
              child: const Text('Confirm Payout'),
            ),
          ],
        ),
      ),
    );
  }
}
