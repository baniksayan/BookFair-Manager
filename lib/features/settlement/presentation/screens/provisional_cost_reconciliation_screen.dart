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
import '../../../inventory/presentation/view_models/inventory_providers.dart';
import '../../../sales/domain/entities/sale_item.dart';
import '../view_models/settlement_providers.dart';

/// Screen 04: Provisional Cost Reconciliation Administrative Workflow Screen.
class ProvisionalCostReconciliationScreen extends ConsumerStatefulWidget {
  const ProvisionalCostReconciliationScreen({super.key, required this.fairId});

  final String fairId;

  @override
  ConsumerState<ProvisionalCostReconciliationScreen> createState() =>
      _ProvisionalCostReconciliationScreenState();
}

class _ProvisionalCostReconciliationScreenState
    extends ConsumerState<ProvisionalCostReconciliationScreen> {
  SaleItem? _selectedItem;
  String? _selectedPurchaseBatchId;
  final _qtyController = TextEditingController();
  final _notesController = TextEditingController();
  bool _isReconciling = false;

  @override
  void dispose() {
    _qtyController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = context.textTheme;
    final provisionalItemsAsync = ref.watch(
      provisionalSaleItemsStreamProvider(widget.fairId),
    );
    final resolutionsAsync = ref.watch(
      provisionalResolutionsStreamProvider(widget.fairId),
    );
    final purchaseBatchesAsync = ref.watch(
      purchaseBatchesStreamProvider(widget.fairId),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Provisional Cost Resolution'),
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
                // Info Banner
                AppCard(
                  backgroundColor: colors.primary.withValues(alpha: 0.08),
                  child: Padding(
                    padding: AppSpacing.insetAll16,
                    child: Row(
                      children: [
                        Icon(Icons.info_outline, color: colors.primary),
                        const SizedBox(width: AppSpacing.s12),
                        Expanded(
                          child: Text(
                            'Titles sold under manager override have provisional acquisition costs. Reconcile them against recorded purchase batches to convert provisional profit to realized profit.',
                            style: textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: AppSpacing.s16),

                // Unresolved Items List
                Text(
                  'Unresolved Cost-Provisional Line Items',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: AppSpacing.s12),

                provisionalItemsAsync.when(
                  data: (items) {
                    if (items.isEmpty) {
                      return AppCard(
                        child: Padding(
                          padding: AppSpacing.insetAll16,
                          child: Text(
                            'All sales in this fair have finalized, verified acquisition costs. No outstanding provisional items.',
                            style: textTheme.bodyMedium,
                          ),
                        ),
                      );
                    }

                    return Column(
                      children: items.map((item) {
                        final isSelected = _selectedItem?.id == item.id;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.s8),
                          child: InkWell(
                            onTap: () {
                              setState(() {
                                _selectedItem = item;
                                _qtyController.text = '${item.quantity}';
                              });
                            },
                            child: AppCard(
                              backgroundColor: isSelected
                                  ? colors.primary.withValues(alpha: 0.12)
                                  : null,
                              child: Padding(
                                padding: AppSpacing.insetAll12,
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.bookTitle,
                                            style: textTheme.titleSmall
                                                ?.copyWith(
                                                  fontWeight: FontWeight.bold,
                                                ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Receipt: ${item.receiptId} • Qty: ${item.quantity}',
                                            style: textTheme.bodySmall,
                                          ),
                                          Text(
                                            'Estimated Cost: ${CurrencyFormatter.formatPaise(item.unitCostPaise)} / unit',
                                            style: textTheme.labelSmall
                                                ?.copyWith(
                                                  color: colors.warning,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    AppBadge(
                                      label: isSelected
                                          ? 'Selected'
                                          : 'Select to Reconcile',
                                      variant: isSelected
                                          ? AppBadgeVariant.success
                                          : AppBadgeVariant.neutral,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                  loading: () => const LinearProgressIndicator(),
                  error: (e, _) => Text('Error loading items: $e'),
                ),

                // Reconciliation Action Card
                if (_selectedItem != null) ...[
                  const SizedBox(height: AppSpacing.s20),
                  AppCard(
                    child: Padding(
                      padding: AppSpacing.insetAll16,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Link to Purchase Batch for "${_selectedItem!.bookTitle}"',
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.s12),
                          purchaseBatchesAsync.when(
                            data: (batches) {
                              if (batches.isEmpty) {
                                return const Text(
                                  'No purchase batches recorded for this fair yet. Record the procurement batch first.',
                                );
                              }

                              return AppDropdown<String>(
                                label: 'Select Purchase Batch',
                                value:
                                    _selectedPurchaseBatchId ??
                                    batches.first.id,
                                items: batches
                                    .map(
                                      (b) => AppDropdownItem<String>(
                                        value: b.id,
                                        subtitle:
                                            'Total: ${CurrencyFormatter.formatPaise(b.totalAcquisitionCostPaise)} • Items: ${b.items.length}',
                                        iconData: Icons.inventory_2_outlined,
                                        child: Text(
                                          'Batch #${b.id.substring(0, 8)}',
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (val) {
                                  setState(() {
                                    _selectedPurchaseBatchId = val;
                                  });
                                },
                              );
                            },
                            loading: () => const LinearProgressIndicator(),
                            error: (e, _) => Text('Error loading batches: $e'),
                          ),
                          const SizedBox(height: AppSpacing.s12),
                          TextField(
                            controller: _qtyController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Reconcile Quantity *',
                            ),
                          ),
                          const SizedBox(height: AppSpacing.s12),
                          TextField(
                            controller: _notesController,
                            decoration: const InputDecoration(
                              labelText: 'Audit Notes / Supplier Invoice Ref',
                              hintText: 'e.g. Associated with Batch #PB-01',
                            ),
                          ),
                          const SizedBox(height: AppSpacing.s16),
                          AppButton(
                            text: 'Commit Cost Reconciliation',
                            isLoading: _isReconciling,
                            onPressed: _commitResolution,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: AppSpacing.s24),

                // History of resolutions
                Text(
                  'Resolved Line Item Adjustments',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: AppSpacing.s12),
                resolutionsAsync.when(
                  data: (resolutions) {
                    if (resolutions.isEmpty) {
                      return AppCard(
                        child: Padding(
                          padding: AppSpacing.insetAll16,
                          child: Text(
                            'No provisional line item resolutions recorded yet.',
                            style: textTheme.bodyMedium,
                          ),
                        ),
                      );
                    }

                    return Column(
                      children: resolutions.map((res) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.s8),
                          child: AppCard(
                            child: Padding(
                              padding: AppSpacing.insetAll12,
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Reconciled ${res.reconciledQuantity} units',
                                        style: textTheme.titleSmall?.copyWith(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      Text(
                                        'Estimated: ${CurrencyFormatter.formatPaise(res.originalEstimatedCostPaise)} → Final: ${CurrencyFormatter.formatPaise(res.finalUnitCostPaise)}',
                                        style: textTheme.bodySmall,
                                      ),
                                      if (res.notes.isNotEmpty)
                                        Text(
                                          res.notes,
                                          style: textTheme.labelSmall,
                                        ),
                                    ],
                                  ),
                                  Text(
                                    '${res.costAdjustmentPaise >= 0 ? '+' : ''}${CurrencyFormatter.formatPaise(res.costAdjustmentPaise)}',
                                    style: textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: res.costAdjustmentPaise <= 0
                                          ? colors.success
                                          : colors.error,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                  loading: () => const LinearProgressIndicator(),
                  error: (e, _) => Text('Error loading resolutions: $e'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _commitResolution() async {
    final item = _selectedItem;
    if (item == null) return;
    final qty = int.tryParse(_qtyController.text) ?? 0;
    if (qty <= 0 || qty > item.quantity) {
      AppSnackbar.showError(
        context,
        'Invalid reconciliation quantity: must be between 1 and ${item.quantity}',
      );
      return;
    }

    setState(() => _isReconciling = true);
    try {
      final batches = await ref.read(
        purchaseBatchesStreamProvider(widget.fairId).future,
      );
      final batchId = _selectedPurchaseBatchId ?? batches.firstOrNull?.id;
      if (batchId == null) {
        if (mounted) {
          AppSnackbar.showError(
            context,
            'Please select a purchase batch to associate with.',
          );
        }
        return;
      }

      final batch = batches.firstWhere((b) => b.id == batchId);
      final purchaseItem = batch.items.firstWhere(
        (pi) => pi.bookId == item.bookId,
        orElse: () => batch.items.isNotEmpty
            ? batch.items.first
            : throw Exception('Batch has no items'),
      );

      await ref
          .read(settlementRepositoryProvider)
          .resolveProvisionalCost(
            fairId: widget.fairId,
            saleReceiptId: item.receiptId,
            saleItemId: item.id,
            purchaseBatchId: batch.id,
            purchaseItemId: purchaseItem.id,
            reconciledQuantity: qty,
            reconciledByUserId: 'manager',
            notes: _notesController.text.trim(),
            clientRequestId: const Uuid().v4(),
          );

      ref.invalidate(provisionalSaleItemsStreamProvider(widget.fairId));
      ref.invalidate(provisionalResolutionsStreamProvider(widget.fairId));
      ref.invalidate(fairSettlementPreviewProvider(widget.fairId));

      if (mounted) {
        AppSnackbar.showSuccess(
          context,
          'Successfully reconciled $qty provisional units against Batch #${batch.id.substring(0, 8)}',
        );
        setState(() {
          _selectedItem = null;
          _notesController.clear();
        });
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.showError(context, 'Reconciliation failed: $e');
      }
    } finally {
      if (mounted) setState(() => _isReconciling = false);
    }
  }
}
