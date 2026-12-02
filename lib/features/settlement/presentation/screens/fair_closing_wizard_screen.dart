import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/components/app_button.dart';
import '../../../../core/components/app_snackbar.dart';
import '../../../../core/components/palette_switcher_button.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/responsive_layout.dart';
import '../../../accounting/presentation/view_models/accounting_providers.dart';
import '../../../book_fairs/presentation/view_models/book_fair_providers.dart';
import '../../../inventory/presentation/view_models/inventory_providers.dart';
import '../view_models/settlement_providers.dart';

/// Screen 05: 5-Step Guided Book Fair Operational and Financial Closing Wizard.
class FairClosingWizardScreen extends ConsumerStatefulWidget {
  const FairClosingWizardScreen({super.key, required this.fairId});

  final String fairId;

  @override
  ConsumerState<FairClosingWizardScreen> createState() =>
      _FairClosingWizardScreenState();
}

class _FairClosingWizardScreenState
    extends ConsumerState<FairClosingWizardScreen> {
  int _currentStep = 0;
  final _closingNotesController = TextEditingController();
  final Set<String> _approvedPartnerIds = {};
  bool _isClosing = false;

  @override
  void dispose() {
    _closingNotesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = context.textTheme;
    final snapshotAsync = ref.watch(fairClosingSnapshotProvider(widget.fairId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Guided Fair Closing Wizard'),
        actions: [
          const PaletteSwitcherButton(compact: true),
          const SizedBox(width: AppSpacing.s8),
        ],
      ),
      body: SafeArea(
        child: ResponsiveContentContainer(
          child: snapshotAsync.when(
            data: (snapshot) {
              if (snapshot != null && !snapshot.isReopened) {
                return Center(
                  child: Padding(
                    padding: AppSpacing.insetAll24,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.lock, size: 64, color: colors.primary),
                        const SizedBox(height: AppSpacing.s16),
                        Text(
                          'Fair Is Already Formally Closed',
                          style: textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s8),
                        Text(
                          'Closed on ${snapshot.closedAt.day}/${snapshot.closedAt.month}/${snapshot.closedAt.year} by ${snapshot.closedByUserId}.\nAll sales and expenditures are immutable.',
                          textAlign: TextAlign.center,
                          style: textTheme.bodyMedium,
                        ),
                        const SizedBox(height: AppSpacing.s24),
                        AppButton(
                          text: 'Back to Settlement Dashboard',
                          onPressed: () => context.pop(),
                        ),
                      ],
                    ),
                  ),
                );
              }

              return Stepper(
                currentStep: _currentStep,
                onStepContinue: () {
                  if (_currentStep < 4) {
                    setState(() => _currentStep++);
                  } else {
                    _executeFinalClosing();
                  }
                },
                onStepCancel: () {
                  if (_currentStep > 0) {
                    setState(() => _currentStep--);
                  } else {
                    context.pop();
                  }
                },
                controlsBuilder: (context, details) {
                  return Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.s16),
                    child: Row(
                      children: [
                        AppButton(
                          text: _currentStep == 4
                              ? 'Execute Formal Closing'
                              : 'Proceed to Next Step',
                          isLoading: _isClosing,
                          onPressed: details.onStepContinue,
                        ),
                        const SizedBox(width: AppSpacing.s12),
                        if (_currentStep > 0)
                          AppButton(
                            text: 'Back',
                            variant: AppButtonVariant.outlined,
                            onPressed: details.onStepCancel,
                          ),
                      ],
                    ),
                  );
                },
                steps: [
                  Step(
                    title: const Text('Step 1 — Operational Closing'),
                    subtitle: const Text('Halt counter sales & expenditures'),
                    isActive: _currentStep >= 0,
                    state: _currentStep > 0
                        ? StepState.complete
                        : StepState.indexed,
                    content: _buildStep1Operational(context),
                  ),
                  Step(
                    title: const Text('Step 2 — Final Inventory Audit'),
                    subtitle: const Text(
                      'System counts vs remaining physical stock',
                    ),
                    isActive: _currentStep >= 1,
                    state: _currentStep > 1
                        ? StepState.complete
                        : StepState.indexed,
                    content: _buildStep2Inventory(context),
                  ),
                  Step(
                    title: const Text('Step 3 — Financial Reconciliation'),
                    subtitle: const Text(
                      'Collections, refunds, dues & provisional costs',
                    ),
                    isActive: _currentStep >= 2,
                    state: _currentStep > 2
                        ? StepState.complete
                        : StepState.indexed,
                    content: _buildStep3Financial(context),
                  ),
                  Step(
                    title: const Text('Step 4 — Partner Settlement Preview'),
                    subtitle: const Text(
                      'Review allocations & gather partner approvals',
                    ),
                    isActive: _currentStep >= 3,
                    state: _currentStep > 3
                        ? StepState.complete
                        : StepState.indexed,
                    content: _buildStep4PartnerPreview(context),
                  ),
                  Step(
                    title: const Text('Step 5 — Final Immutable Closing'),
                    subtitle: const Text(
                      'Lock records & capture immutable snapshot',
                    ),
                    isActive: _currentStep >= 4,
                    state: _currentStep == 4
                        ? StepState.indexed
                        : StepState.complete,
                    content: _buildStep5FinalSnapshot(context),
                  ),
                ],
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text('Error: $e'),
          ),
        ),
      ),
    );
  }

  Widget _buildStep1Operational(BuildContext context) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Closing this fair will transition the POS counter and financial ledgers into an immutable, read-only state. No new sales or unauthorized expenses will be permitted once finalized.',
        ),
        const SizedBox(height: AppSpacing.s12),
        Container(
          padding: AppSpacing.insetAll12,
          decoration: BoxDecoration(
            color: colors.warning.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: colors.warning),
          ),
          child: Row(
            children: [
              Icon(Icons.warning_amber, color: colors.warning),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Ensure all cashier shifts have submitted their final POS tenders and sales returns before proceeding.',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStep2Inventory(BuildContext context) {
    final inventoryAsync = ref.watch(booksStreamProvider(widget.fairId));
    return inventoryAsync.when(
      data: (books) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Recorded Title Count: ${books.length}'),
            const SizedBox(height: 8),
            const Text(
              'Unsold books may be carried forward to another fair using the Carry-Forward module after closing.',
            ),
          ],
        );
      },
      loading: () => const LinearProgressIndicator(),
      error: (e, _) => Text('Error: $e'),
    );
  }

  Widget _buildStep3Financial(BuildContext context) {
    final colors = context.colors;
    final metrics = ref.watch(financialMetricsProvider(widget.fairId));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Gross Revenue: ${CurrencyFormatter.formatPaise(metrics.totalGrossSalesPaise)}',
        ),
        Text(
          'Sales Refunds: ${CurrencyFormatter.formatPaise(metrics.totalSalesRefundsPaise)}',
        ),
        Text(
          'Operating Expenses: ${CurrencyFormatter.formatPaise(metrics.totalExpensesPaise)}',
        ),
        Text(
          'Net Operating Profit: ${CurrencyFormatter.formatPaise(metrics.netProfitPaise)}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        if (metrics.provisionalCogsPaise > 0)
          Padding(
            padding: const EdgeInsets.only(top: 8.0),
            child: Text(
              'Notice: ₹${(metrics.provisionalGrossProfitPaise / 100).toStringAsFixed(2)} is held back in reserve for unresolved provisional sales.',
              style: TextStyle(color: colors.warning),
            ),
          ),
      ],
    );
  }

  Widget _buildStep4PartnerPreview(BuildContext context) {
    final settlementsAsync = ref.watch(
      fairSettlementPreviewProvider(widget.fairId),
    );
    final partnersAsync = ref.watch(
      partnersForFairStreamProvider(widget.fairId),
    );

    return settlementsAsync.when(
      data: (settlements) {
        return partnersAsync.when(
          data: (partners) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Verify partner settlement positions and check off approvals:',
                ),
                const SizedBox(height: 8),
                ...settlements.map((s) {
                  final isApproved = _approvedPartnerIds.contains(s.partnerId);
                  return CheckboxListTile(
                    title: Text(
                      '${s.partnerName}: Net Payable ${CurrencyFormatter.formatPaise(s.netPayablePaise)} (${s.profitSharePercentage}% share)',
                    ),
                    subtitle: Text(
                      'Reimbursements: ₹${(s.outstandingReimbursementPaise / 100).toStringAsFixed(2)} • Profit: ₹${(s.profitSharePaise / 100).toStringAsFixed(2)}',
                    ),
                    value: isApproved,
                    onChanged: (val) {
                      setState(() {
                        if (val == true) {
                          _approvedPartnerIds.add(s.partnerId);
                        } else {
                          _approvedPartnerIds.remove(s.partnerId);
                        }
                      });
                    },
                  );
                }),
              ],
            );
          },
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => Text('Error: $e'),
        );
      },
      loading: () => const LinearProgressIndicator(),
      error: (e, _) => Text('Error: $e'),
    );
  }

  Widget _buildStep5FinalSnapshot(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Executing formal fair closing creates a permanent, immutable snapshot of all metrics, partner dues, and inventory. This action cannot be silently undone.',
        ),
        const SizedBox(height: AppSpacing.s12),
        TextField(
          controller: _closingNotesController,
          decoration: const InputDecoration(
            labelText: 'Formal Fair Closing Notes / Memorandum',
            hintText: 'e.g. Completed with all partner approvals',
          ),
        ),
      ],
    );
  }

  Future<void> _executeFinalClosing() async {
    setState(() => _isClosing = true);
    try {
      await ref
          .read(settlementRepositoryProvider)
          .closeFair(
            fairId: widget.fairId,
            closedByUserId: 'manager',
            notes: _closingNotesController.text.trim(),
            approvalPartnerIds: _approvedPartnerIds.toList(),
            clientRequestId: const Uuid().v4(),
          );

      ref.invalidate(fairClosingSnapshotProvider(widget.fairId));
      ref.invalidate(bookFairsStreamProvider);

      if (mounted) {
        AppSnackbar.showSuccess(
          context,
          'Book fair formally closed and snapshot created successfully.',
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.showError(context, 'Fair closing failed: $e');
      }
    } finally {
      if (mounted) setState(() => _isClosing = false);
    }
  }
}
