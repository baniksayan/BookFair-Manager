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
import '../../../../core/utils/responsive_layout.dart';
import '../../../book_fairs/presentation/view_models/book_fair_providers.dart';
import '../../domain/entities/profit_sharing_agreement.dart';
import '../view_models/settlement_providers.dart';

/// Screen 03: Profit-Sharing Agreement Configuration and Governance Screen.
class ProfitSharingAgreementScreen extends ConsumerStatefulWidget {
  const ProfitSharingAgreementScreen({super.key, required this.fairId});

  final String fairId;

  @override
  ConsumerState<ProfitSharingAgreementScreen> createState() =>
      _ProfitSharingAgreementScreenState();
}

class _ProfitSharingAgreementScreenState
    extends ConsumerState<ProfitSharingAgreementScreen> {
  ProfitSharingMethod _selectedMethod = ProfitSharingMethod.equal;
  final Map<String, TextEditingController> _controllers = {};
  final _notesController = TextEditingController();
  bool _isSaving = false;

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = context.textTheme;
    final agreementAsync = ref.watch(
      profitSharingAgreementProvider(widget.fairId),
    );
    final partnersAsync = ref.watch(
      partnersForFairStreamProvider(widget.fairId),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profit-Sharing Agreement'),
        actions: [
          const PaletteSwitcherButton(compact: true),
          const SizedBox(width: AppSpacing.s8),
        ],
      ),
      body: SafeArea(
        child: ResponsiveContentContainer(
          child: SingleChildScrollView(
            padding: AppSpacing.insetAll16,
            child: agreementAsync.when(
              data: (agreement) {
                return partnersAsync.when(
                  data: (partners) {
                    if (partners.isEmpty) {
                      return AppCard(
                        child: Padding(
                          padding: AppSpacing.insetAll16,
                          child: Text(
                            'No partners registered for this fair.',
                            style: textTheme.bodyMedium,
                          ),
                        ),
                      );
                    }

                    // Initialize controllers if empty
                    for (final p in partners) {
                      if (!_controllers.containsKey(p.id)) {
                        final existingPct =
                            agreement?.partnerShares[p.id] ??
                            (100.0 / partners.length);
                        _controllers[p.id] = TextEditingController(
                          text: existingPct.toStringAsFixed(2),
                        );
                      }
                    }

                    // Calculate current sum
                    double currentTotal = 0.0;
                    for (final c in _controllers.values) {
                      currentTotal += double.tryParse(c.text) ?? 0.0;
                    }
                    final isTotalValid = (currentTotal - 100.0).abs() < 0.05;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Agreement Metadata
                        if (agreement != null)
                          AppCard(
                            child: Padding(
                              padding: AppSpacing.insetAll16,
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Agreement Version ${agreement.version}',
                                        style: textTheme.titleSmall?.copyWith(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Method: ${agreement.method.displayName}',
                                        style: textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                  AppBadge(
                                    label: agreement.isFinalized
                                        ? 'Finalized & Approved'
                                        : 'Draft Agreement',
                                    variant: agreement.isFinalized
                                        ? AppBadgeVariant.success
                                        : AppBadgeVariant.neutral,
                                  ),
                                ],
                              ),
                            ),
                          ),

                        const SizedBox(height: AppSpacing.s16),

                        // Method Selector
                        AppDropdown<ProfitSharingMethod>(
                          label: 'Profit Distribution Method',
                          value: _selectedMethod,
                          items: ProfitSharingMethod.values
                              .map(
                                (m) => AppDropdownItem<ProfitSharingMethod>(
                                  value: m,
                                  iconData: Icons.pie_chart,
                                  child: Text(m.displayName),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() {
                                _selectedMethod = val;
                                _applyMethodPreset(val, partners);
                              });
                            }
                          },
                        ),

                        const SizedBox(height: AppSpacing.s20),

                        // Partner Shares Input Form
                        AppCard(
                          child: Padding(
                            padding: AppSpacing.insetAll16,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Partner Distribution Percentages',
                                  style: textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.s12),
                                ...partners.map((p) {
                                  final controller = _controllers[p.id]!;
                                  return Padding(
                                    padding: const EdgeInsets.only(
                                      bottom: AppSpacing.s12,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          flex: 2,
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                p.fullName,
                                                style: textTheme.bodyMedium
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                              ),
                                              Text(
                                                p.role.displayName,
                                                style: textTheme.labelSmall
                                                    ?.copyWith(
                                                      color:
                                                          colors.textSecondary,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: AppSpacing.s16),
                                        Expanded(
                                          child: TextField(
                                            controller: controller,
                                            keyboardType: TextInputType.number,
                                            decoration: const InputDecoration(
                                              suffixText: '%',
                                              isDense: true,
                                            ),
                                            onChanged: (_) => setState(() {}),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }),
                                const Divider(),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Total Allocation',
                                      style: textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      '${currentTotal.toStringAsFixed(2)}% / 100.00%',
                                      style: textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.bold,
                                        color: isTotalValid
                                            ? colors.success
                                            : colors.error,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: AppSpacing.s16),

                        TextField(
                          controller: _notesController,
                          decoration: const InputDecoration(
                            labelText: 'Agreement Notes / Rationale',
                            hintText: 'e.g. Unanimously agreed by partners on opening day',
                          ),
                        ),

                        const SizedBox(height: AppSpacing.s20),

                        AppButton(
                          text: 'Save & Ratify Agreement',
                          isLoading: _isSaving,
                          onPressed: isTotalValid ? _saveAgreement : null,
                        ),
                      ],
                    );
                  },
                  loading: () => const LinearProgressIndicator(),
                  error: (e, _) => Text('Error loading partners: $e'),
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Text('Error loading agreement: $e'),
            ),
          ),
        ),
      ),
    );
  }

  void _applyMethodPreset(ProfitSharingMethod method, List<dynamic> partners) {
    if (partners.isEmpty) return;

    if (method == ProfitSharingMethod.equal) {
      final base = (100.0 / partners.length);
      for (final p in partners) {
        _controllers[p.id]?.text = base.toStringAsFixed(2);
      }
    }
  }

  Future<void> _saveAgreement() async {
    final shares = <String, double>{};
    for (final entry in _controllers.entries) {
      shares[entry.key] = double.tryParse(entry.value.text) ?? 0.0;
    }

    setState(() => _isSaving = true);
    try {
      final agreement = ProfitSharingAgreement(
        id: const Uuid().v4(),
        fairId: widget.fairId,
        method: _selectedMethod,
        partnerShares: shares,
        effectiveDate: DateTime.now(),
        isFinalized: true,
        notes: _notesController.text.trim(),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      await ref.read(settlementRepositoryProvider).saveAgreement(agreement);
      ref.invalidate(profitSharingAgreementProvider(widget.fairId));
      ref.invalidate(fairSettlementPreviewProvider(widget.fairId));

      if (mounted) {
        AppSnackbar.showSuccess(
          context,
          'Profit-sharing agreement saved and ratified.',
        );
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.showError(context, 'Error saving agreement: $e');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}
