import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/components/app_card.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../services/import/import_validator_service.dart';
import '../view_models/sync_providers.dart';

class ImportPreviewScreen extends ConsumerStatefulWidget {
  const ImportPreviewScreen({super.key, required this.packageBytes});

  final Uint8List packageBytes;

  @override
  ConsumerState<ImportPreviewScreen> createState() => _ImportPreviewScreenState();
}

class _ImportPreviewScreenState extends ConsumerState<ImportPreviewScreen> {
  ImportPreviewResult? _preview;
  bool _isLoading = true;
  bool _isMerging = false;

  @override
  void initState() {
    super.initState();
    _loadPreview();
  }

  Future<void> _loadPreview() async {
    final validator = ref.read(importValidatorServiceProvider);
    final result = await validator.validateAndPreview(widget.packageBytes);
    if (mounted) {
      setState(() {
        _preview = result;
        _isLoading = false;
      });
    }
  }

  Future<void> _confirmMerge() async {
    if (_preview == null || !_preview!.isValid) return;

    setState(() => _isMerging = true);
    try {
      final mergeEngine = ref.read(entityMergeEngineProvider);
      final result = await mergeEngine.mergePackageData(
        _preview!,
        resolvingUserId: 'Manager / Station Operator',
      );

      ref.invalidate(syncConflictsNotifierProvider);
      ref.invalidate(exchangeHistoryNotifierProvider);

      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          title: const Text('Data Merged Successfully'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Applied Records: ${result.appliedRecordsCount}'),
              Text('Skipped Duplicates: ${result.skippedDuplicatesCount}'),
              Text('Quarantined Conflicts: ${result.quarantinedConflictsCount}'),
              if (result.inventoryDeficitWarnings.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text(
                  'Inventory Warnings:',
                  style: TextStyle(fontWeight: FontWeight.bold, color: Colors.orange),
                ),
                ...result.inventoryDeficitWarnings.map(
                  (w) => Text('• $w', style: const TextStyle(fontSize: 12, color: Colors.brown)),
                ),
              ],
            ],
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                Navigator.pop(context); // Return to Hub
              },
              child: const Text('Done'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Merge failed: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isMerging = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Validating Package...')),
        body: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: AppSpacing.md),
              Text('Verifying ZIP checksums, schema compatibility & integrity...'),
            ],
          ),
        ),
      );
    }

    final preview = _preview!;
    final manifest = preview.manifest;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Package Import Preview'),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.xl + MediaQuery.of(context).viewPadding.bottom,
          ),
          children: [
          // If Invalid: Show Fatal Errors
          if (!preview.isValid) ...[
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(AppRadius.medium),
                border: Border.all(color: Colors.red.shade300),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.error_outline, color: Colors.red.shade800, size: 28),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        'Package Validation Failed',
                        style: TextStyle(
                          color: Colors.red.shade900,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  ...preview.validationErrors.map(
                    (err) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text('• $err', style: TextStyle(color: Colors.red.shade800, fontSize: 13)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Go Back'),
            ),
          ] else ...[
            // Manifest Summary Card
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        manifest!.exportType.displayName,
                        style: context.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: Colors.green.shade300),
                        ),
                        child: Text(
                          'VALIDATED',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.green.shade800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text('Source Device: ${manifest.sourceDeviceName} (${manifest.sourceDeviceId.substring(0, 8)}...)'),
                  Text('Exported: ${manifest.exportTimestampUtc.toLocal().toString().substring(0, 16)}'),
                  Text('Package Size: ${(preview.packageBytesLength / 1024).toStringAsFixed(1)} KB'),
                ],
              ),
            ),

            const SizedBox(height: AppSpacing.md),

            // Statistics Grid
            Row(
              children: [
                Expanded(
                  child: _MetricTile(
                    title: 'New Records',
                    value: '${preview.newRecordsCount}',
                    color: Colors.green.shade700,
                    bgColor: Colors.green.shade50,
                    icon: Icons.add_circle_outline,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _MetricTile(
                    title: 'Duplicates',
                    value: '${preview.duplicateRecordsCount}',
                    color: Colors.grey.shade700,
                    bgColor: Colors.grey.shade100,
                    icon: Icons.check_circle_outline,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _MetricTile(
                    title: 'Conflicts',
                    value: '${preview.conflictingRecordsCount}',
                    color: preview.conflictingRecordsCount > 0 ? Colors.orange.shade800 : Colors.green.shade700,
                    bgColor: preview.conflictingRecordsCount > 0 ? Colors.orange.shade50 : Colors.grey.shade50,
                    icon: Icons.warning_amber_rounded,
                  ),
                ),
              ],
            ),

            const SizedBox(height: AppSpacing.md),

            // Entity Breakdown
            Text(
              'INCLUDED ENTITIES',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: colors.textSecondary,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: preview.extractedData.entries.map((entry) {
                  return ListTile(
                    dense: true,
                    title: Text(entry.key.replaceAll('_', ' ').toUpperCase()),
                    trailing: Text(
                      '${entry.value.length} items',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  );
                }).toList(),
              ),
            ),

            if (preview.missingReferences.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                'MISSING EXTERNAL REFERENCES',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.orange.shade800,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              AppCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: preview.missingReferences.map((ref) => Text('• $ref')).toList(),
                ),
              ),
            ],

            const SizedBox(height: AppSpacing.xl),

            // Action Buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _isMerging ? null : () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colors.primary,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _isMerging ? null : _confirmMerge,
                    child: _isMerging
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Text('Confirm & Merge Data'),
                  ),
                ),
              ],
            ),
          ],
        ],
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.title,
    required this.value,
    required this.color,
    required this.bgColor,
    required this.icon,
  });

  final String title;
  final String value;
  final Color color;
  final Color bgColor;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(AppRadius.small),
        border: Border.all(color: color.withAlpha(80)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            style: TextStyle(fontSize: 11, color: color),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
