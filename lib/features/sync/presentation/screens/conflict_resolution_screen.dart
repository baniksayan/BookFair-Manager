import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/components/app_card.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../domain/entities/sync_conflict.dart';
import '../view_models/sync_providers.dart';

class ConflictResolutionScreen extends ConsumerWidget {
  const ConflictResolutionScreen({super.key});

  Future<void> _resolveConflictDialog({
    required BuildContext context,
    required WidgetRef ref,
    required SyncConflict conflict,
    required SyncConflictStatus resolution,
  }) async {
    final noteController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Confirm: ${resolution.name.toUpperCase()}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Entity: ${conflict.entityType} (${conflict.entityId})'),
            const SizedBox(height: 12),
            TextField(
              controller: noteController,
              decoration: const InputDecoration(
                labelText: 'Audit Reason / Manager Notes',
                hintText: 'e.g., Authorized verified count after stock reconciliation',
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirm Resolution'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(syncConflictsNotifierProvider.notifier).resolve(
        conflictId: conflict.conflictId,
        resolution: resolution,
        resolvingUserId: 'Authorized Station Manager',
        notes: noteController.text.trim().isEmpty ? 'Manual resolution' : noteController.text.trim(),
      );

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Conflict resolved and audit trail updated.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final conflictsAsync = ref.watch(syncConflictsNotifierProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Quarantined Sync Conflicts'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(syncConflictsNotifierProvider),
          ),
        ],
      ),
      body: conflictsAsync.when(
        data: (conflicts) {
          if (conflicts.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.check_circle_outline, color: Colors.green.shade700, size: 48),
                  const SizedBox(height: AppSpacing.sm),
                  const Text(
                    'Zero Quarantined Conflicts',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'All offline multi-device data is fully reconciled.',
                    style: TextStyle(color: Colors.grey),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(AppSpacing.md),
            itemCount: conflicts.length,
            itemBuilder: (context, index) {
              final conflict = conflicts[index];
              return AppCard(
                margin: const EdgeInsets.only(bottom: AppSpacing.md),
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.warning_amber_rounded, color: Colors.amber.shade800),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                conflict.conflictType.displayName,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Entity: ${conflict.entityType} • ID: ${conflict.entityId}',
                                style: TextStyle(fontSize: 12, color: colors.textSecondary),
                              ),
                              if (conflict.resolutionNotes != null && conflict.resolutionNotes!.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  conflict.resolutionNotes!,
                                  style: TextStyle(fontSize: 12, color: Colors.brown.shade800),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 20),
                    // Comparison Preview
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(AppRadius.small),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'LOCAL DATA',
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _formatJson(conflict.localValueJson),
                                  style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.blue.shade50,
                              borderRadius: BorderRadius.circular(AppRadius.small),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'INCOMING DATA',
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.blue.shade900),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _formatJson(conflict.incomingValueJson),
                                  style: TextStyle(fontSize: 11, fontFamily: 'monospace', color: Colors.blue.shade900),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    // Action Buttons
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton(
                          onPressed: () => _resolveConflictDialog(
                            context: context,
                            ref: ref,
                            conflict: conflict,
                            resolution: SyncConflictStatus.resolvedKeepLocal,
                          ),
                          child: const Text('Keep Local'),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        ElevatedButton(
                          onPressed: () => _resolveConflictDialog(
                            context: context,
                            ref: ref,
                            conflict: conflict,
                            resolution: SyncConflictStatus.resolvedAcceptIncoming,
                          ),
                          child: const Text('Accept Incoming'),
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

  String _formatJson(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return const JsonEncoder.withIndent('  ').convert(decoded);
    } catch (_) {
      return raw;
    }
  }
}
