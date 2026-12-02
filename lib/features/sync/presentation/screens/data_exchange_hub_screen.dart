import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/components/app_card.dart';
import '../../../../core/components/app_dropdown.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../book_fairs/presentation/view_models/book_fair_providers.dart';
import '../../domain/entities/exchange_package_log.dart';
import '../view_models/sync_providers.dart';
import 'import_preview_screen.dart';

class DataExchangeHubScreen extends ConsumerStatefulWidget {
  const DataExchangeHubScreen({super.key});

  @override
  ConsumerState<DataExchangeHubScreen> createState() => _DataExchangeHubScreenState();
}

class _DataExchangeHubScreenState extends ConsumerState<DataExchangeHubScreen> {
  String? _selectedFairId;
  bool _isLoading = false;

  Future<void> _editDeviceName(String currentName) async {
    final controller = TextEditingController(text: currentName);
    final newName = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit Device Name'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: 'Device Display Name',
            hintText: 'e.g., Counter 1 (Arjun)',
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (newName != null && newName.isNotEmpty && newName != currentName) {
      await ref.read(deviceIdentityNotifierProvider.notifier).updateName(newName);
    }
  }

  Future<void> _handleExport(ExchangeExportType type) async {
    if (type != ExchangeExportType.fullBackup && _selectedFairId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a Book Fair for this export mode.')),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final exportService = ref.read(dataExchangeExportServiceProvider);
      List<int> bytes;

      switch (type) {
        case ExchangeExportType.fullBackup:
          bytes = await exportService.exportFullBackup();
          break;
        case ExchangeExportType.selectedFair:
          bytes = await exportService.exportSelectedFair(_selectedFairId!);
          break;
        case ExchangeExportType.incrementalUpdate:
          bytes = await exportService.exportIncrementalUpdate(
            fairId: _selectedFairId!,
            since: DateTime.now().subtract(const Duration(days: 7)),
          );
          break;
        case ExchangeExportType.partnerHandoff:
          bytes = await exportService.exportPartnerHandoff(_selectedFairId!);
          break;
      }

      // Save to temporary exchange file for sharing
      final tempDir = await getTemporaryDirectory();
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final file = File('${tempDir.path}/bookfair_${type.name}_$timestamp.bfmshare');
      await file.writeAsBytes(bytes);

      ref.invalidate(exchangeHistoryNotifierProvider);

      if (!mounted) return;
      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Package Generated Successfully'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Mode: ${type.displayName}'),
              const SizedBox(height: 8),
              Text('Size: ${(bytes.length / 1024).toStringAsFixed(1)} KB'),
              const SizedBox(height: 8),
              Text('Path: ${file.path}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
              const SizedBox(height: 12),
              const Text(
                'You can now transfer this .bfmshare package via WhatsApp, Bluetooth, USB or AirDrop to other partner devices.',
                style: TextStyle(fontSize: 13),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Done'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export failed: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleImportFromBytes(Uint8List bytes) async {
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (context) => ImportPreviewScreen(packageBytes: bytes),
      ),
    );
  }

  Future<void> _handleImportFromFile(File file) async {
    try {
      final bytes = await file.readAsBytes();
      await _handleImportFromBytes(bytes);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to read package: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _pickExternalBfmshareFile() async {
    const channel = MethodChannel('com.bookfair.manager/file_picker');
    try {
      final result = await channel.invokeMapMethod<String, dynamic>(
        'pickBfmshareFile',
      );
      if (result == null) return;
      final name = (result['name'] as String?) ?? '';
      final rawBytes = result['bytes'];
      if (!name.toLowerCase().endsWith('.bfmshare')) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Please select a valid .bfmshare package file.'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }
      if (rawBytes is Uint8List) {
        await _handleImportFromBytes(rawBytes);
      } else if (rawBytes is List<int>) {
        await _handleImportFromBytes(Uint8List.fromList(rawBytes));
      }
    } on MissingPluginException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('External storage picker is available on Android devices.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open file picker: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final deviceAsync = ref.watch(deviceIdentityNotifierProvider);
    final conflictsAsync = ref.watch(syncConflictsNotifierProvider);
    final historyAsync = ref.watch(exchangeHistoryNotifierProvider);
    final fairsAsync = ref.watch(bookFairsStreamProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Offline Data Exchange'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              ref.invalidate(deviceIdentityNotifierProvider);
              ref.invalidate(syncConflictsNotifierProvider);
              ref.invalidate(exchangeHistoryNotifierProvider);
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                // 1. Device Identity Banner
                deviceAsync.when(
                  data: (device) => AppCard(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: colors.primary.withAlpha(25),
                                borderRadius: BorderRadius.circular(AppRadius.small),
                              ),
                              child: Icon(Icons.phonelink, color: colors.primary, size: 28),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    device.deviceName,
                                    style: context.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Device ID: ${device.deviceId.substring(0, 16)}...',
                                    style: TextStyle(fontSize: 12, color: colors.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () => _editDeviceName(device.deviceName),
                            ),
                          ],
                        ),
                        const Divider(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Schema Version: v${device.schemaVersion}',
                              style: TextStyle(fontSize: 12, color: colors.textSecondary),
                            ),
                            Text(
                              'App Version: ${device.appVersion}',
                              style: TextStyle(fontSize: 12, color: colors.textSecondary),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  loading: () => const LinearProgressIndicator(),
                  error: (e, _) => Text('Error: $e'),
                ),

                const SizedBox(height: AppSpacing.md),

                // 2. Active Conflicts Warning (if any)
                conflictsAsync.when(
                  data: (conflicts) {
                    if (conflicts.isEmpty) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: InkWell(
                        onTap: () => context.pushNamed(RouteNames.syncConflicts),
                        borderRadius: BorderRadius.circular(AppRadius.medium),
                        child: Container(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade50,
                            borderRadius: BorderRadius.circular(AppRadius.medium),
                            border: Border.all(color: Colors.amber.shade400, width: 1.5),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.warning_amber_rounded, color: Colors.amber.shade800, size: 32),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${conflicts.length} Sync Conflict(s) Quarantined',
                                      style: TextStyle(
                                        color: Colors.amber.shade900,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Multi-device discrepancies require manager authorization.',
                                      style: TextStyle(color: Colors.amber.shade800, fontSize: 13),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(Icons.chevron_right, color: Colors.amber.shade800),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                  loading: () => const SizedBox.shrink(),
                  error: (_, _) => const SizedBox.shrink(),
                ),

                // 3. Book Fair Selector
                fairsAsync.when(
                  data: (fairs) {
                    if (fairs.isEmpty) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md),
                      child: AppDropdown<String>(
                        label: 'Select Book Fair for Exchange',
                        value: _selectedFairId ?? fairs.first.id,
                        items: fairs
                            .map((f) => AppDropdownItem<String>(
                                  value: f.id,
                                  label: f.name,
                                  child: Text(f.name),
                                ))
                            .toList(),
                        onChanged: (val) => setState(() => _selectedFairId = val),
                      ),
                    );
                  },
                  loading: () => const SizedBox.shrink(),
                  error: (_, _) => const SizedBox.shrink(),
                ),

                // 4. Export Actions Card
                Text(
                  'EXPORT PACKAGES (.bfmshare)',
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
                    children: [
                      ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.blue.shade50,
                          child: Icon(Icons.cloud_upload_outlined, color: Colors.blue.shade700),
                        ),
                        title: const Text('Export Full Backup'),
                        subtitle: const Text('Entire database, all fairs, books, and financial ledgers'),
                        trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                        onTap: () => _handleExport(ExchangeExportType.fullBackup),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.green.shade50,
                          child: Icon(Icons.storefront_outlined, color: Colors.green.shade700),
                        ),
                        title: const Text('Export Selected Fair'),
                        subtitle: const Text('Selected fair, its partners, sales, stock, and expenses'),
                        trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                        onTap: () => _handleExport(ExchangeExportType.selectedFair),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.orange.shade50,
                          child: Icon(Icons.update_outlined, color: Colors.orange.shade700),
                        ),
                        title: const Text('Export Incremental Delta'),
                        subtitle: const Text('Only new sales, expenses & stock updates since checkpoint'),
                        trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                        onTap: () => _handleExport(ExchangeExportType.incrementalUpdate),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.purple.shade50,
                          child: Icon(Icons.handshake_outlined, color: Colors.purple.shade700),
                        ),
                        title: const Text('Partner Handoff Package'),
                        subtitle: const Text('Handover fair catalog and opening stock to a partner'),
                        trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                        onTap: () => _handleExport(ExchangeExportType.partnerHandoff),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppSpacing.lg),

                // 5. Import Section
                Text(
                  'IMPORT DATA PACKAGE',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: colors.textSecondary,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                AppCard(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Icon(Icons.download_for_offline_outlined, color: colors.primary, size: 32),
                          const SizedBox(width: AppSpacing.md),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Import .bfmshare Package',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Two-stage safe merge: previews additions, skips duplicates, quarantines conflicts.',
                                  style: TextStyle(fontSize: 13, color: Colors.grey),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size.fromHeight(44),
                          backgroundColor: colors.primary,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.file_open),
                        label: const Text('Select .bfmshare File to Preview'),
                        onPressed: () async {
                          final tempDir = await getTemporaryDirectory();
                          final files = tempDir
                              .listSync()
                              .whereType<File>()
                              .where((f) => f.path.endsWith('.bfmshare'))
                              .toList()
                            ..sort(
                              (a, b) => b.lastModifiedSync().compareTo(
                                a.lastModifiedSync(),
                              ),
                            );

                          if (!context.mounted) return;

                          if (files.isEmpty) {
                            await _pickExternalBfmshareFile();
                            return;
                          }

                          showModalBottomSheet<void>(
                            context: context,
                            builder: (sheetCtx) => SafeArea(
                              top: false,
                              child: ListView(
                                shrinkWrap: true,
                                padding: const EdgeInsets.all(AppSpacing.md),
                                children: [
                                  const Text(
                                    'Import .bfmshare Package',
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                  ),
                                  const Divider(),
                                  ListTile(
                                    leading: Icon(Icons.folder_open, color: colors.primary),
                                    title: const Text('Browse Device Storage (Downloads / Drive)'),
                                    subtitle: const Text('Pick a .bfmshare file received via WhatsApp, USB, or Files'),
                                    onTap: () {
                                      Navigator.pop(sheetCtx);
                                      _pickExternalBfmshareFile();
                                    },
                                  ),
                                  const Divider(),
                                  const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 4),
                                    child: Text(
                                      'APP EXCHANGE DIRECTORY',
                                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
                                    ),
                                  ),
                                  ...files.map(
                                    (f) => ListTile(
                                      leading: const Icon(Icons.archive),
                                      title: Text(f.uri.pathSegments.last),
                                      subtitle: Text('${(f.lengthSync() / 1024).toStringAsFixed(1)} KB'),
                                      onTap: () {
                                        Navigator.pop(sheetCtx);
                                        _handleImportFromFile(f);
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppSpacing.lg),

                // 6. Exchange History List
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'EXCHANGE AUDIT TRAIL',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: colors.textSecondary,
                        letterSpacing: 0.8,
                      ),
                    ),
                    TextButton(
                      onPressed: () => context.pushNamed(RouteNames.syncHistory),
                      child: const Text('View All'),
                    ),
                  ],
                ),
                historyAsync.when(
                  data: (logs) {
                    if (logs.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                        child: Center(
                          child: Text('No package exports or imports logged yet.', style: TextStyle(color: Colors.grey)),
                        ),
                      );
                    }
                    return Column(
                      children: logs.take(5).map((l) {
                        final isExport = l.direction == ExchangeDirection.export;
                        return AppCard(
                          margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          child: ListTile(
                            leading: Icon(
                              isExport ? Icons.upload : Icons.download,
                              color: isExport ? Colors.blue : Colors.green,
                            ),
                            title: Text(
                              '${l.exportType.displayName} (${isExport ? 'Export' : 'Import'})',
                              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                            ),
                            subtitle: Text(
                              '${l.recordsCount} records • ${l.createdAt.toLocal().toString().substring(0, 16)}',
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: l.status == ExchangeLogStatus.applied ||
                                        l.status == ExchangeLogStatus.generated
                                    ? Colors.green.shade50
                                    : Colors.orange.shade50,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                l.status.name.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: l.status == ExchangeLogStatus.applied ||
                                          l.status == ExchangeLogStatus.generated
                                      ? Colors.green.shade800
                                      : Colors.orange.shade800,
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                  loading: () => const LinearProgressIndicator(),
                  error: (e, _) => Text('Error loading history: $e'),
                ),
              ],
            ),
    );
  }
}
