import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/components/app_card.dart';
import '../../domain/entities/exchange_package_log.dart';
import '../view_models/sync_providers.dart';

class ExchangeHistoryScreen extends ConsumerWidget {
  const ExchangeHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(exchangeHistoryNotifierProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Exchange Audit Trail'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(exchangeHistoryNotifierProvider),
          ),
        ],
      ),
      body: historyAsync.when(
        data: (logs) {
          if (logs.isEmpty) {
            return const Center(
              child: Text('No package exports or imports logged yet.', style: TextStyle(color: Colors.grey)),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(AppSpacing.md),
            itemCount: logs.length,
            itemBuilder: (context, index) {
              final log = logs[index];
              final isExport = log.direction == ExchangeDirection.export;

              return AppCard(
                margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: isExport ? Colors.blue.shade50 : Colors.green.shade50,
                          child: Icon(
                            isExport ? Icons.upload : Icons.download,
                            color: isExport ? Colors.blue.shade700 : Colors.green.shade700,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${log.exportType.displayName} (${isExport ? 'Export' : 'Import'})',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Package ID: ${log.packageId}',
                                style: const TextStyle(fontSize: 12, color: Colors.grey),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: log.status == ExchangeLogStatus.applied ||
                                    log.status == ExchangeLogStatus.generated
                                ? Colors.green.shade50
                                : Colors.orange.shade50,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            log.status.name.toUpperCase(),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: log.status == ExchangeLogStatus.applied ||
                                      log.status == ExchangeLogStatus.generated
                                  ? Colors.green.shade800
                                  : Colors.orange.shade800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Records: ${log.recordsCount}', style: const TextStyle(fontSize: 12)),
                        Text('Conflicts: ${log.conflictsCount}', style: const TextStyle(fontSize: 12)),
                        Text(
                          log.createdAt.toLocal().toString().substring(0, 16),
                          style: const TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
      ),
    );
  }
}
