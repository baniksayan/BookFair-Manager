import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/book.dart';
import '../../domain/entities/purchase_batch.dart';
import '../../domain/entities/purchase_item.dart';
import '../../domain/services/inventory_cost_calculator.dart';
import 'inventory_providers.dart';

/// Aggregated metrics state for the Inventory Dashboard.
class InventoryDashboardSummary {
  const InventoryDashboardSummary({
    this.totalUniqueTitles = 0,
    this.totalPhysicalCopies = 0,
    this.totalPurchaseValuePaise = 0,
    this.currentStockValuationPaise = 0,
    this.lowStockBooks = const [],
    this.outOfStockBooks = const [],
    this.recentBatches = const [],
  });

  final int totalUniqueTitles;
  final int totalPhysicalCopies;
  final int totalPurchaseValuePaise;
  final int currentStockValuationPaise;
  final List<BookStockInfo> lowStockBooks;
  final List<BookStockInfo> outOfStockBooks;
  final List<PurchaseBatch> recentBatches;

  double get totalPurchaseValue => totalPurchaseValuePaise / 100.0;
  double get currentStockValuation => currentStockValuationPaise / 100.0;
}

class BookStockInfo {
  const BookStockInfo({required this.book, required this.availableStock});

  final Book book;
  final int availableStock;
}

/// Computes live aggregated inventory metrics from Hive reactive streams.
final inventoryDashboardSummaryProvider =
    Provider.family<AsyncValue<InventoryDashboardSummary>, String?>((
      ref,
      fairId,
    ) {
      final booksAsync = ref.watch(booksStreamProvider(fairId));
      final batchesAsync = ref.watch(purchaseBatchesStreamProvider(fairId));
      final movementsAsync = ref.watch(stockMovementsStreamProvider(fairId));
      final allPurchaseItemsAsync = ref.watch(allPurchaseItemsStreamProvider);

      if (booksAsync.isLoading || batchesAsync.isLoading) {
        return const AsyncValue.loading();
      }

      if (booksAsync.hasError) {
        return AsyncValue.error(booksAsync.error!, booksAsync.stackTrace!);
      }
      if (batchesAsync.hasError) {
        return AsyncValue.error(batchesAsync.error!, batchesAsync.stackTrace!);
      }

      final books = booksAsync.value ?? [];
      final batches = batchesAsync.value ?? [];
      final movements = movementsAsync.value ?? [];
      final purchaseItems = allPurchaseItemsAsync.value ?? [];

      // Total Purchase Value = strictly vendor procurement outlays across purchase batches
      var totalPurchasePaise = 0;
      for (final batch in batches) {
        totalPurchasePaise += batch.totalAcquisitionCostPaise;
      }

      // Compute on-hand stock per book and total remaining asset valuation
      var totalCopies = 0;
      var currentValuationPaise = 0;
      final lowStock = <BookStockInfo>[];
      final outOfStock = <BookStockInfo>[];

      final itemsByBook = <String, List<PurchaseItem>>{};
      for (final item in purchaseItems) {
        itemsByBook.putIfAbsent(item.bookId, () => []).add(item);
      }

      for (final book in books) {
        final bookMovements =
            movements.where((m) => m.bookId == book.id).toList();
        final qty = bookMovements.isNotEmpty
            ? InventoryCostCalculator.calculateAvailableStock(bookMovements)
            : (book.isPreviousStock ? book.openingStockQuantity : 0);

        if (qty > 0) {
          totalCopies += qty;
          final bookItems = itemsByBook[book.id] ?? [];
          final avgCostPaise = bookItems.isNotEmpty
              ? InventoryCostCalculator.calculateBookWeightedAverageCostPaise(
                  book: book,
                  purchaseItemsForBook: bookItems,
                )
              : (book.estimatedCostPaise ?? 0);
          currentValuationPaise += qty * avgCostPaise;

          if (qty <= 5) {
            lowStock.add(BookStockInfo(book: book, availableStock: qty));
          }
        } else {
          outOfStock.add(BookStockInfo(book: book, availableStock: 0));
        }
      }

      final summary = InventoryDashboardSummary(
        totalUniqueTitles: books.length,
        totalPhysicalCopies: totalCopies,
        totalPurchaseValuePaise: totalPurchasePaise,
        currentStockValuationPaise: currentValuationPaise,
        lowStockBooks: lowStock,
        outOfStockBooks: outOfStock,
        recentBatches: batches.take(5).toList(),
      );

      return AsyncValue.data(summary);
    });
