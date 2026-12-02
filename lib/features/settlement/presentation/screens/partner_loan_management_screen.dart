import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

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
import '../../../book_fairs/presentation/view_models/book_fair_providers.dart';
import '../../../cashbook/presentation/view_models/cashbook_providers.dart';
import '../../domain/entities/partner_loan.dart';
import '../view_models/settlement_providers.dart';

/// Screen 07: Partner Loan and Advance Management Screen (Disbursement & Repayment).
class PartnerLoanManagementScreen extends ConsumerStatefulWidget {
  const PartnerLoanManagementScreen({super.key, required this.fairId});

  final String fairId;

  @override
  ConsumerState<PartnerLoanManagementScreen> createState() =>
      _PartnerLoanManagementScreenState();
}

class _PartnerLoanManagementScreenState
    extends ConsumerState<PartnerLoanManagementScreen> {
  String? _selectedPartnerId;
  String? _selectedAccountId;
  final _amountController = TextEditingController();
  final _termsController = TextEditingController();
  final _notesController = TextEditingController();
  bool _isDisbursing = false;

  @override
  void dispose() {
    _amountController.dispose();
    _termsController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = context.textTheme;
    final partnersAsync = ref.watch(
      partnersForFairStreamProvider(widget.fairId),
    );
    final loansAsync = ref.watch(partnerLoansStreamProvider(widget.fairId));
    final accountsAsync = ref.watch(
      cashbookAccountsStreamProvider(widget.fairId),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Partner Loans & Advances'),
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
                // Info Card
                AppCard(
                  backgroundColor: colors.primary.withValues(alpha: 0.08),
                  child: Padding(
                    padding: AppSpacing.insetAll16,
                    child: Row(
                      children: [
                        Icon(Icons.account_balance, color: colors.primary),
                        const SizedBox(width: AppSpacing.s12),
                        Expanded(
                          child: Text(
                            'Partner loans are temporary repayable debt obligations owed by the business to partners. They do not constitute permanent equity investment or business profit.',
                            style: textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: AppSpacing.s16),

                // Record Loan Disbursement Card
                AppCard(
                  child: Padding(
                    padding: AppSpacing.insetAll16,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Record New Partner Loan / Advance',
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s12),
                        partnersAsync.when(
                          data: (partners) {
                            if (partners.isEmpty) {
                              return const Text(
                                'No partners registered for this fair.',
                              );
                            }
                            _selectedPartnerId ??= partners.first.id;
                            return AppDropdown<String>(
                              label: 'Lending Partner',
                              value: _selectedPartnerId!,
                              items: partners
                                  .map(
                                    (p) => AppDropdownItem<String>(
                                      value: p.id,
                                      subtitle: p.role.displayName,
                                      iconData: Icons.person_outline,
                                      child: Text(p.fullName),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _selectedPartnerId = val);
                                }
                              },
                            );
                          },
                          loading: () => const LinearProgressIndicator(),
                          error: (e, _) => Text('Error: $e'),
                        ),
                        const SizedBox(height: AppSpacing.s12),
                        TextField(
                          controller: _amountController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Loan Principal Amount (₹) *',
                            hintText: 'e.g. 5000.00',
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s12),
                        accountsAsync.when(
                          data: (accounts) {
                            if (accounts.isEmpty) {
                              return const Text(
                                'No cashbook accounts available.',
                              );
                            }
                            _selectedAccountId ??= accounts.first.id;
                            return AppDropdown<String>(
                              label: 'Deposit Funds Into Account',
                              value: _selectedAccountId!,
                              items: accounts
                                  .map(
                                    (a) => AppDropdownItem<String>(
                                      value: a.id,
                                      subtitle:
                                          'Balance: ${CurrencyFormatter.formatPaise(a.currentBalancePaise)}',
                                      iconData:
                                          Icons.account_balance_wallet_outlined,
                                      child: Text(a.accountName),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _selectedAccountId = val);
                                }
                              },
                            );
                          },
                          loading: () => const LinearProgressIndicator(),
                          error: (e, _) => Text('Error: $e'),
                        ),
                        const SizedBox(height: AppSpacing.s12),
                        TextField(
                          controller: _termsController,
                          decoration: const InputDecoration(
                            labelText: 'Agreed Repayment Terms',
                            hintText: 'e.g. Repay from fair sales before profit split',
                          ),
                        ),
                        const SizedBox(height: AppSpacing.s16),
                        AppButton(
                          text: 'Disburse & Record Loan',
                          isLoading: _isDisbursing,
                          onPressed: _disburseLoan,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: AppSpacing.s24),

                // Active & Past Loans List
                Text(
                  'Partner Loans & Repayment Status',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: AppSpacing.s12),

                loansAsync.when(
                  data: (loans) {
                    if (loans.isEmpty) {
                      return AppCard(
                        child: Padding(
                          padding: AppSpacing.insetAll16,
                          child: Text(
                            'No partner loans recorded for this fair.',
                            style: textTheme.bodyMedium,
                          ),
                        ),
                      );
                    }

                    return Column(
                      children: loans.map((loan) {
                        return Padding(
                          padding: const EdgeInsets.only(
                            bottom: AppSpacing.s12,
                          ),
                          child: AppCard(
                            child: Padding(
                              padding: AppSpacing.insetAll16,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        loan.partnerName,
                                        style: textTheme.titleSmall?.copyWith(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      AppBadge(
                                        label: loan.status.displayName,
                                        variant:
                                            loan.status ==
                                                PartnerLoanStatus.repaid
                                            ? AppBadgeVariant.success
                                            : AppBadgeVariant.neutral,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'Principal: ${CurrencyFormatter.formatPaise(loan.disbursedAmountPaise)}',
                                        style: textTheme.bodySmall,
                                      ),
                                      Text(
                                        'Repaid: ${CurrencyFormatter.formatPaise(loan.repaidAmountPaise)}',
                                        style: textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Outstanding Debt: ${CurrencyFormatter.formatPaise(loan.outstandingAmountPaise)}',
                                    style: textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: loan.outstandingAmountPaise > 0
                                          ? colors.error
                                          : colors.success,
                                    ),
                                  ),
                                  if (loan.terms.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      'Terms: ${loan.terms}',
                                      style: textTheme.labelSmall?.copyWith(
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ),
                                  ],
                                  if (loan.outstandingAmountPaise > 0) ...[
                                    const SizedBox(height: 12),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: AppButton(
                                        text: 'Repay Loan',
                                        variant: AppButtonVariant.outlined,
                                        size: AppButtonSize.small,
                                        onPressed: () =>
                                            _showRepayDialog(context, loan),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                  loading: () => const LinearProgressIndicator(),
                  error: (e, _) => Text('Error loading loans: $e'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _disburseLoan() async {
    final amountRupees = double.tryParse(_amountController.text) ?? 0.0;
    final amountPaise = (amountRupees * 100).round();
    final partnerId = _selectedPartnerId;
    final accountId = _selectedAccountId;

    if (amountPaise <= 0 || partnerId == null || accountId == null) {
      AppSnackbar.showError(
        context,
        'Please enter a valid loan amount, partner, and account.',
      );
      return;
    }

    setState(() => _isDisbursing = true);
    try {
      await ref
          .read(settlementRepositoryProvider)
          .recordPartnerLoanDisbursement(
            fairId: widget.fairId,
            partnerId: partnerId,
            loanAmountPaise: amountPaise,
            paymentMethod: 'cash',
            destinationAccountId: accountId,
            terms: _termsController.text.trim(),
            notes: _notesController.text.trim(),
            clientRequestId: const Uuid().v4(),
          );

      ref.invalidate(partnerLoansStreamProvider(widget.fairId));
      ref.invalidate(cashbookAccountsStreamProvider(widget.fairId));

      if (mounted) {
        AppSnackbar.showSuccess(
          context,
          'Partner loan of ₹$amountRupees recorded and deposited into account.',
        );
        _amountController.clear();
        _termsController.clear();
        _notesController.clear();
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.showError(context, 'Loan disbursement failed: $e');
      }
    } finally {
      if (mounted) setState(() => _isDisbursing = false);
    }
  }

  void _showRepayDialog(BuildContext context, PartnerLoan loan) {
    final repayAmountController = TextEditingController(
      text: (loan.outstandingAmountPaise / 100).toStringAsFixed(2),
    );
    final accounts =
        ref
            .watch(cashbookAccountsStreamProvider(widget.fairId))
            .asData
            ?.value ??
        [];

    if (accounts.isEmpty) {
      AppSnackbar.showError(context, 'No cashbook account found to pay from.');
      return;
    }

    String selectedAccountId = accounts.first.id;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          title: Text('Repay Loan to ${loan.partnerName}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Outstanding Debt: ${CurrencyFormatter.formatPaise(loan.outstandingAmountPaise)}',
              ),
              const SizedBox(height: AppSpacing.s12),
              TextField(
                controller: repayAmountController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Repayment Amount (₹) *',
                ),
              ),
              const SizedBox(height: AppSpacing.s12),
              DropdownButtonFormField<String>(
                initialValue: selectedAccountId,
                decoration: const InputDecoration(
                  labelText: 'Pay From Account',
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
                    double.tryParse(repayAmountController.text) ?? 0.0;
                final amountPaise = (amountRupees * 100).round();
                if (amountPaise <= 0) return;
                Navigator.pop(ctx);
                try {
                  await ref
                      .read(settlementRepositoryProvider)
                      .recordPartnerLoanRepayment(
                        fairId: widget.fairId,
                        loanId: loan.id,
                        repaymentAmountPaise: amountPaise,
                        paymentMethod: 'cash',
                        sourceAccountId: selectedAccountId,
                        clientRequestId: const Uuid().v4(),
                        notes: 'Repaid loan to ${loan.partnerName}',
                      );
                  ref.invalidate(partnerLoansStreamProvider(widget.fairId));
                  ref.invalidate(cashbookAccountsStreamProvider(widget.fairId));
                  if (context.mounted) {
                    AppSnackbar.showSuccess(
                      context,
                      'Repayment of ₹$amountRupees recorded successfully.',
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    AppSnackbar.showError(context, 'Repayment failed: $e');
                  }
                }
              },
              child: const Text('Confirm Repayment'),
            ),
          ],
        ),
      ),
    );
  }
}
