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
import '../../../inventory/presentation/view_models/inventory_providers.dart';
import '../../domain/entities/inventory_transfer.dart';
import '../view_models/settlement_providers.dart';

/// Screen 06: Inventory Carry-Forward (Stock Transfer) Workflow Screen.
class InventoryCarryForwardScreen extends ConsumerStatefulWidget {
  const InventoryCarryForwardScreen({super.key, required this.sourceFairId});

  final String sourceFairId;

  @override
  ConsumerState<InventoryCarryForwardScreen> createState() =>
      _InventoryCarryForwardScreenState();
}

class _InventoryCarryForwardScreenState
    extends ConsumerState<InventoryCarryForwardScreen> {
  String? _selectedDestinationFairId;
  final Map<String, int> _transferQuantities = {};
  final _notesController = TextEditingController();
  bool _isTransferring = false;

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = context.textTheme;

    final fairsAsync = ref.watch(bookFairsStreamProvider);
    final booksAsync = ref.watch(booksStreamProvider(widget.sourceFairId));
    final stockMovementsAsync = ref.watch(
      stockMovementsStreamProvider(widget.sourceFairId),
    );
    final transferHistoryAsync = ref.watch(
      inventoryTransfersStreamProvider(widget.sourceFairId),
    );
    final movements = stockMovementsAsync.value ?? [];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Inventory Carry-Forward'),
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
                        Icon(Icons.sync_alt, color: colors.primary),
                        const SizedBox(width: AppSpacing.s12),
                        Expanded(
                          child: Text(
                            'Carry forward unsold book inventory to another fair. Stock is atomically deducted from the source fair and added to the destination fair while strictly preserving the original unit cost basis.',
                            style: textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: AppSpacing.s16),

                // Destination Fair Selection
                fairsAsync.when(
                  data: (fairs) {
                    final destinationFairs = fairs
                        .where(
                          (f) => f.id != widget.sourceFairId && !f.isArchived,
                        )
                        .toList();

                    if (destinationFairs.isEmpty) {
                      return AppCard(
                        child: Padding(
                          padding: AppSpacing.insetAll16,
                          child: Text(
                            'No other active destination fairs found. Create a destination fair first to carry forward stock.',
                            style: textTheme.bodyMedium,
                          ),
                        ),
                      );
                    }

                    _selectedDestinationFairId ??= destinationFairs.first.id;

                    return AppDropdown<String>(
                      label: 'Destination Fair (Carry Stock Into)',
                      value: _selectedDestinationFairId!,
                      items: destinationFairs
                          .map(
                            (f) => AppDropdownItem<String>(
                              value: f.id,
                              subtitle: '${f.location} • ${f.city}',
                              iconData: Icons.storefront,
                              child: Text(f.name),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedDestinationFairId = val);
                        }
                      },
                    );
                  },
                  loading: () => const LinearProgressIndicator(),
                  error: (e, _) => Text('Error loading destination fairs: $e'),
                ),

                const SizedBox(height: AppSpacing.s20),

                // Book Selection List
                Text(
                  'Select Titles & Transfer Quantities',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: AppSpacing.s12),

                booksAsync.when(
                  data: (books) {
                    if (books.isEmpty) {
                      return AppCard(
                        child: Padding(
                          padding: AppSpacing.insetAll16,
                          child: Text(
                            'No books available in source fair.',
                            style: textTheme.bodyMedium,
                          ),
                        ),
                      );
                    }

                    return Column(
                      children: books.map((book) {
                        final currentTransferQty =
                            _transferQuantities[book.id] ?? 0;
                        final availableStock = movements
                            .where((m) => m.bookId == book.id)
                            .fold<int>(0, (sum, m) => sum + m.netDelta);
                        final unitCostPaise =
                            book.estimatedCostPaise ??
                            book.defaultSellingPricePaise;

                        return Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.s8),
                          child: AppCard(
                            child: Padding(
                              padding: AppSpacing.insetAll12,
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: 2,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          book.title,
                                          style: textTheme.titleSmall?.copyWith(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        Text(
                                          'Available: $availableStock copies',
                                          style: textTheme.bodySmall,
                                        ),
                                        Text(
                                          'Cost: ${CurrencyFormatter.formatPaise(unitCostPaise)} / copy',
                                          style: textTheme.labelSmall?.copyWith(
                                            color: colors.primary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Row(
                                    children: [
                                      IconButton(
                                        icon: const Icon(
                                          Icons.remove_circle_outline,
                                        ),
                                        onPressed: currentTransferQty > 0
                                            ? () {
                                                setState(() {
                                                  _transferQuantities[book.id] =
                                                      currentTransferQty - 1;
                                                });
                                              }
                                            : null,
                                      ),
                                      Text(
                                        '$currentTransferQty',
                                        style: textTheme.titleSmall?.copyWith(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(
                                          Icons.add_circle_outline,
                                        ),
                                        onPressed:
                                            currentTransferQty < availableStock
                                            ? () {
                                                setState(() {
                                                  _transferQuantities[book.id] =
                                                      currentTransferQty + 1;
                                                });
                                              }
                                            : null,
                                      ),
                                      TextButton(
                                        onPressed: () {
                                          setState(() {
                                            _transferQuantities[book.id] =
                                                availableStock;
                                          });
                                        },
                                        child: const Text('All'),
                                      ),
                                    ],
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
                  error: (e, _) => Text('Error loading books: $e'),
                ),

                const SizedBox(height: AppSpacing.s16),

                TextField(
                  controller: _notesController,
                  decoration: const InputDecoration(
                    labelText: 'Transfer Notes / Audit Memo',
                    hintText:
                        'e.g. Carried forward unsold stock post fair closing',
                  ),
                ),

                const SizedBox(height: AppSpacing.s20),

                AppButton(
                  text: 'Execute Inventory Carry-Forward',
                  isLoading: _isTransferring,
                  onPressed: _executeTransfer,
                ),

                const SizedBox(height: AppSpacing.s24),

                // History of transfers
                Text(
                  'Carry-Forward Transfer History',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: AppSpacing.s12),

                transferHistoryAsync.when(
                  data: (transfers) {
                    if (transfers.isEmpty) {
                      return AppCard(
                        child: Padding(
                          padding: AppSpacing.insetAll16,
                          child: Text(
                            'No inventory transfers recorded for this fair yet.',
                            style: textTheme.bodyMedium,
                          ),
                        ),
                      );
                    }

                    return Column(
                      children: transfers.map((t) {
                        final isSource = t.sourceFairId == widget.sourceFairId;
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
                                        isSource
                                            ? 'Transferred Out to Destination'
                                            : 'Transferred In from Source',
                                        style: textTheme.titleSmall?.copyWith(
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      Text(
                                        '${t.totalUnitsTransferred} books • Total Valuation: ${CurrencyFormatter.formatPaise(t.totalValuationPaise)}',
                                        style: textTheme.bodySmall,
                                      ),
                                      Text(
                                        '${t.transferDate.day}/${t.transferDate.month}/${t.transferDate.year}',
                                        style: textTheme.labelSmall,
                                      ),
                                    ],
                                  ),
                                  AppBadge(
                                    label: t.status.displayName,
                                    variant: AppBadgeVariant.success,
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
                  error: (e, _) => Text('Error loading transfers: $e'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _executeTransfer() async {
    final destFairId = _selectedDestinationFairId;
    if (destFairId == null) {
      AppSnackbar.showError(context, 'Please select a destination fair.');
      return;
    }

    final books = await ref.read(
      booksStreamProvider(widget.sourceFairId).future,
    );
    if (!mounted) return;
    final itemsToTransfer = <TransferItem>[];

    for (final book in books) {
      final qty = _transferQuantities[book.id] ?? 0;
      if (qty > 0) {
        itemsToTransfer.add(
          TransferItem(
            bookId: book.id,
            bookTitle: book.title,
            isbn: book.isbn13 ?? book.isbn10 ?? '',
            quantity: qty,
            unitCostBasisPaise:
                book.estimatedCostPaise ?? book.defaultSellingPricePaise,
          ),
        );
      }
    }

    if (itemsToTransfer.isEmpty) {
      if (mounted) {
        AppSnackbar.showError(
          context,
          'Please select at least one copy of a book to transfer.',
        );
      }
      return;
    }

    setState(() => _isTransferring = true);
    try {
      await ref
          .read(settlementRepositoryProvider)
          .transferInventory(
            sourceFairId: widget.sourceFairId,
            destinationFairId: destFairId,
            responsiblePartnerId: 'manager',
            items: itemsToTransfer,
            notes: _notesController.text.trim(),
            clientRequestId: const Uuid().v4(),
          );

      ref.invalidate(inventoryTransfersStreamProvider(widget.sourceFairId));
      ref.invalidate(booksStreamProvider(widget.sourceFairId));
      ref.invalidate(booksStreamProvider(destFairId));

      if (mounted) {
        AppSnackbar.showSuccess(
          context,
          'Successfully carried forward ${itemsToTransfer.fold<int>(0, (s, i) => s + i.quantity)} books to destination fair.',
        );
        setState(() {
          _transferQuantities.clear();
          _notesController.clear();
        });
      }
    } catch (e) {
      if (mounted) {
        AppSnackbar.showError(context, 'Inventory transfer failed: $e');
      }
    } finally {
      if (mounted) setState(() => _isTransferring = false);
    }
  }
}
