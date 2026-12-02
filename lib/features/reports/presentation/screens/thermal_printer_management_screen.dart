import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_radius.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/components/app_card.dart';
import '../../../../core/components/palette_switcher_button.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/utils/responsive_layout.dart';
import '../../services/thermal/printer_models.dart';
import '../view_models/reports_providers.dart';

class ThermalPrinterManagementScreen extends ConsumerStatefulWidget {
  const ThermalPrinterManagementScreen({super.key});

  @override
  ConsumerState<ThermalPrinterManagementScreen> createState() =>
      _ThermalPrinterManagementScreenState();
}

class _ThermalPrinterManagementScreenState
    extends ConsumerState<ThermalPrinterManagementScreen> {
  late PaperWidth _selectedPaperWidth;
  late bool _enablePaperCut;
  late bool _enableBengaliRaster;
  late int _feedLines;
  bool _isInitialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isInitialized) {
      final config = ref.read(thermalPrinterControllerProvider).config;
      _selectedPaperWidth = config.paperWidth;
      _enablePaperCut = config.enablePaperCut;
      _enableBengaliRaster = config.enableBengaliRaster;
      _feedLines = config.feedLines;
      _isInitialized = true;
    }
  }

  Future<void> _saveConfig() async {
    final currentConfig = ref.read(thermalPrinterControllerProvider).config;
    final updated = currentConfig.copyWith(
      paperWidth: _selectedPaperWidth,
      enablePaperCut: _enablePaperCut,
      enableBengaliRaster: _enableBengaliRaster,
      feedLines: _feedLines,
    );
    await ref
        .read(thermalPrinterControllerProvider.notifier)
        .updateConfig(updated);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Printer preferences updated successfully!'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textTheme = context.textTheme;
    final state = ref.watch(thermalPrinterControllerProvider);
    final controller = ref.read(thermalPrinterControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Thermal Printers & POS Hardware'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Scan for Printers',
            onPressed: state.isScanning ? null : controller.scanDevices,
          ),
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
                // Status banner if any
                if (state.statusMessage != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: AppSpacing.s16),
                    padding: AppSpacing.insetAll12,
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(AppRadius.small),
                      border: Border.all(
                        color: colors.primary.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 20,
                          color: colors.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            state.statusMessage!,
                            style: textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                // Current Connected Printer Card
                AppCard(
                  child: Padding(
                    padding: AppSpacing.insetAll16,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Connection Status',
                              style: textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            _StatusBadge(status: state.status),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (state.connectedDevice != null) ...[
                          Text(
                            state.connectedDevice!.name,
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: colors.primary,
                            ),
                          ),
                          Text(
                            'Address: ${state.connectedDevice!.address} (${state.connectedDevice!.connectionType.displayName})',
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.onSurface.withValues(alpha: 0.65),
                            ),
                          ),
                        ] else ...[
                          Text(
                            'No thermal printer connected. You can scan for Bluetooth/USB/Network printers below or use the Virtual Simulator.',
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.onSurface.withValues(alpha: 0.7),
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed:
                                    state.status == PrinterStatus.connected
                                    ? controller.disconnect
                                    : null,
                                icon: const Icon(Icons.link_off, size: 18),
                                label: const Text('Disconnect'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: colors.primary,
                                  foregroundColor: colors.onPrimary,
                                ),
                                onPressed: controller.testPrint,
                                icon: const Icon(Icons.receipt_long, size: 18),
                                label: const Text('Test Print'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: AppSpacing.s20),

                // Hardware Preferences Card
                AppCard(
                  child: Padding(
                    padding: AppSpacing.insetAll16,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Printer Hardware Preferences',
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Roll Width Picker
                        Text('Roll Paper Width', style: textTheme.labelLarge),
                        const SizedBox(height: 8),
                        SegmentedButton<PaperWidth>(
                          segments: const [
                            ButtonSegment(
                              value: PaperWidth.mm58,
                              label: Text('58 mm (Mobile)'),
                              icon: Icon(Icons.receipt_outlined),
                            ),
                            ButtonSegment(
                              value: PaperWidth.mm80,
                              label: Text('80 mm (Counter)'),
                              icon: Icon(Icons.table_restaurant_outlined),
                            ),
                          ],
                          selected: {_selectedPaperWidth},
                          onSelectionChanged: (vals) {
                            setState(() => _selectedPaperWidth = vals.first);
                          },
                        ),

                        const SizedBox(height: 16),

                        // Auto Cut Switch
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Automatic Paper Cut'),
                          subtitle: const Text(
                            'Sends GS V cut sequence after receipt completion',
                          ),
                          value: _enablePaperCut,
                          onChanged: (val) =>
                              setState(() => _enablePaperCut = val),
                        ),

                        // Bengali / Unicode Raster Switch
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Bengali / Unicode 1-Bit Raster'),
                          subtitle: const Text(
                            'Converts Indic text to monochrome bitmap (GS v 0)',
                          ),
                          value: _enableBengaliRaster,
                          onChanged: (val) =>
                              setState(() => _enableBengaliRaster = val),
                        ),

                        // Extra Feed Lines
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Extra Feed Lines: $_feedLines',
                                style: textTheme.bodyMedium,
                              ),
                            ),
                            Slider(
                              value: _feedLines.toDouble(),
                              min: 1,
                              max: 6,
                              divisions: 5,
                              onChanged: (val) =>
                                  setState(() => _feedLines = val.toInt()),
                            ),
                          ],
                        ),

                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.tonal(
                            onPressed: _saveConfig,
                            child: const Text('Save Hardware Preferences'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: AppSpacing.s20),

                // Discovered Printers List
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Discovered Hardware & Virtual Devices',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (state.isScanning)
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      TextButton.icon(
                        onPressed: controller.scanDevices,
                        icon: const Icon(Icons.search, size: 16),
                        label: const Text('Scan'),
                      ),
                  ],
                ),
                const SizedBox(height: 8),

                if (state.discoveredDevices.isEmpty)
                  Padding(
                    padding: AppSpacing.insetAll24,
                    child: Center(
                      child: Text(
                        'Tap "Scan" to detect nearby Bluetooth, USB, or Network printers.',
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.onSurface.withValues(alpha: 0.6),
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                else
                  ...state.discoveredDevices.map((device) {
                    final isConnected = state.connectedDevice?.id == device.id;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.s8),
                      child: AppCard(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: colors.primary.withValues(
                              alpha: 0.1,
                            ),
                            child: Icon(
                              _getDeviceIcon(device.connectionType),
                              color: colors.primary,
                            ),
                          ),
                          title: Text(
                            device.name,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            '${device.connectionType.displayName} • ${device.address}',
                          ),
                          trailing: isConnected
                              ? const Chip(
                                  label: Text('Connected'),
                                  backgroundColor: Colors.green,
                                  labelStyle: TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                  ),
                                )
                              : OutlinedButton(
                                  onPressed: () => controller.connect(device),
                                  child: const Text('Connect'),
                                ),
                        ),
                      ),
                    );
                  }),

                const SizedBox(height: AppSpacing.s20),

                // Spool Print Jobs History
                Text(
                  'Recent Spool Jobs',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),

                if (state.recentJobs.isEmpty)
                  Padding(
                    padding: AppSpacing.insetAll16,
                    child: Center(
                      child: Text(
                        'No recent print jobs.',
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.onSurface.withValues(alpha: 0.6),
                        ),
                      ),
                    ),
                  )
                else
                  ...state.recentJobs
                      .take(5)
                      .map(
                        (job) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            job.status == PrintJobStatus.completed
                                ? Icons.check_circle
                                : job.status == PrintJobStatus.failed
                                ? Icons.error
                                : Icons.hourglass_top,
                            color: job.status == PrintJobStatus.completed
                                ? Colors.green
                                : job.status == PrintJobStatus.failed
                                ? Colors.red
                                : Colors.orange,
                          ),
                          title: Text(
                            'Receipt ${job.receiptNumber} (${job.totalBytes} bytes)',
                          ),
                          subtitle: Text(
                            '${job.fairName} • ${job.status.displayName}',
                          ),
                        ),
                      ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  IconData _getDeviceIcon(PrinterConnectionType type) {
    switch (type) {
      case PrinterConnectionType.bluetoothClassic:
      case PrinterConnectionType.bluetoothBle:
        return Icons.bluetooth;
      case PrinterConnectionType.usb:
        return Icons.usb;
      case PrinterConnectionType.network:
        return Icons.wifi;
      case PrinterConnectionType.mockVirtual:
        return Icons.computer;
    }
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final PrinterStatus status;

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;
    switch (status) {
      case PrinterStatus.connected:
        bg = Colors.green.shade100;
        fg = Colors.green.shade800;
        break;
      case PrinterStatus.connecting:
      case PrinterStatus.printing:
      case PrinterStatus.scanning:
        bg = Colors.orange.shade100;
        fg = Colors.orange.shade800;
        break;
      case PrinterStatus.error:
        bg = Colors.red.shade100;
        fg = Colors.red.shade800;
        break;
      case PrinterStatus.disconnected:
        bg = Colors.grey.shade200;
        fg = Colors.grey.shade700;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.small),
      ),
      child: Text(
        status.displayName,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: fg),
      ),
    );
  }
}
