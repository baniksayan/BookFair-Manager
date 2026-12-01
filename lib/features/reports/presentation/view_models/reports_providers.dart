import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/services/report_data_aggregator.dart';
import '../../services/csv/csv_export_service.dart';
import '../../services/excel/excel_report_service.dart';
import '../../services/file/file_export_service.dart';
import '../../services/pdf/pdf_report_service.dart';
import '../../services/thermal/esc_pos_receipt_formatter.dart';
import '../../services/thermal/print_job_manager.dart';
import '../../services/thermal/printer_connection_service.dart';
import '../../services/thermal/printer_discovery_service.dart';
import '../../services/thermal/printer_models.dart';
import '../../services/thermal/printer_settings_repository.dart';
import '../../services/thermal/thermal_printer_service.dart';
import '../../services/txt/txt_export_service.dart';

/// Provider for pure reporting data aggregator.
final reportDataAggregatorProvider = Provider<ReportDataAggregator>((ref) {
  return const ReportDataAggregator();
});

/// Provider for PDF generation service.
final pdfReportServiceProvider = Provider<PdfReportService>((ref) {
  return const PdfReportService();
});

/// Provider for Excel generation service.
final excelReportServiceProvider = Provider<ExcelReportService>((ref) {
  return const ExcelReportService();
});

/// Provider for CSV export service.
final csvExportServiceProvider = Provider<CsvExportService>((ref) {
  return const CsvExportService();
});

/// Provider for TXT export service.
final txtExportServiceProvider = Provider<TxtExportService>((ref) {
  return const TxtExportService();
});

/// Provider for File export and OS share sheet service.
final fileExportServiceProvider = Provider<FileExportService>((ref) {
  return const FileExportService();
});

/// Provider for Printer Settings Repository.
final printerSettingsRepositoryProvider = Provider<PrinterSettingsRepository>((
  ref,
) {
  return const PrinterSettingsRepositoryImpl();
});

/// Provider for Printer Discovery Service.
final printerDiscoveryServiceProvider = Provider<PrinterDiscoveryService>((
  ref,
) {
  final service = PrinterDiscoveryServiceImpl();
  ref.onDispose(service.dispose);
  return service;
});

/// Provider for Printer Connection Service.
final printerConnectionServiceProvider = Provider<PrinterConnectionService>((
  ref,
) {
  final service = PrinterConnectionServiceImpl();
  ref.onDispose(service.dispose);
  return service;
});

/// Provider for Print Job Manager.
final printJobManagerProvider = Provider<PrintJobManager>((ref) {
  final manager = PrintJobManager();
  ref.onDispose(manager.dispose);
  return manager;
});

/// Provider for ESC/POS Receipt Formatter.
final escPosReceiptFormatterProvider = Provider<EscPosReceiptFormatter>((ref) {
  return const EscPosReceiptFormatter();
});

/// Coordinator service for thermal printing.
final thermalPrinterServiceProvider = Provider<ThermalPrinterService>((ref) {
  final discovery = ref.watch(printerDiscoveryServiceProvider);
  final connection = ref.watch(printerConnectionServiceProvider);
  final settings = ref.watch(printerSettingsRepositoryProvider);
  final formatter = ref.watch(escPosReceiptFormatterProvider);
  final jobs = ref.watch(printJobManagerProvider);

  return ThermalPrinterService(
    discoveryService: discovery,
    connectionService: connection,
    settingsRepository: settings,
    formatter: formatter,
    jobManager: jobs,
  );
});

/// State for Thermal Printer UI.
class ThermalPrinterUiState {
  const ThermalPrinterUiState({
    this.discoveredDevices = const [],
    this.connectedDevice,
    this.status = PrinterStatus.disconnected,
    this.config = const PrinterConfig(),
    this.isScanning = false,
    this.recentJobs = const [],
    this.statusMessage,
  });

  final List<PrinterDevice> discoveredDevices;
  final PrinterDevice? connectedDevice;
  final PrinterStatus status;
  final PrinterConfig config;
  final bool isScanning;
  final List<PrintJob> recentJobs;
  final String? statusMessage;

  ThermalPrinterUiState copyWith({
    List<PrinterDevice>? discoveredDevices,
    PrinterDevice? connectedDevice,
    bool clearConnectedDevice = false,
    PrinterStatus? status,
    PrinterConfig? config,
    bool? isScanning,
    List<PrintJob>? recentJobs,
    String? statusMessage,
    bool clearStatusMessage = false,
  }) {
    return ThermalPrinterUiState(
      discoveredDevices: discoveredDevices ?? this.discoveredDevices,
      connectedDevice: clearConnectedDevice
          ? null
          : (connectedDevice ?? this.connectedDevice),
      status: status ?? this.status,
      config: config ?? this.config,
      isScanning: isScanning ?? this.isScanning,
      recentJobs: recentJobs ?? this.recentJobs,
      statusMessage: clearStatusMessage
          ? null
          : (statusMessage ?? this.statusMessage),
    );
  }
}

class ThermalPrinterController extends Notifier<ThermalPrinterUiState> {
  @override
  ThermalPrinterUiState build() {
    _init();
    return const ThermalPrinterUiState();
  }

  ThermalPrinterService get _service => ref.read(thermalPrinterServiceProvider);

  Future<void> _init() async {
    final cfg = await _service.getConfig();
    state = state.copyWith(config: cfg);

    _service.statusStream.listen((status) {
      state = state.copyWith(
        status: status,
        connectedDevice: _service.connectedDevice,
      );
    });

    _service.jobManager.jobsStream.listen((jobs) {
      state = state.copyWith(recentJobs: jobs);
    });
  }

  Future<void> scanDevices() async {
    state = state.copyWith(isScanning: true, clearStatusMessage: true);
    try {
      final devices = await _service.scanPrinters();
      state = state.copyWith(
        discoveredDevices: devices,
        isScanning: false,
        statusMessage: 'Discovered ${devices.length} printer(s)',
      );
    } catch (e) {
      state = state.copyWith(
        isScanning: false,
        statusMessage: 'Scan failed: $e',
      );
    }
  }

  Future<bool> connect(PrinterDevice device) async {
    state = state.copyWith(statusMessage: 'Connecting to ${device.name}...');
    final success = await _service.connect(device);
    if (success) {
      final cfg = await _service.getConfig();
      state = state.copyWith(
        connectedDevice: device,
        config: cfg,
        statusMessage: 'Connected to ${device.name}',
      );
    } else {
      state = state.copyWith(
        statusMessage: 'Failed to connect to ${device.name}',
      );
    }
    return success;
  }

  Future<void> disconnect() async {
    await _service.disconnect();
    state = state.copyWith(
      clearConnectedDevice: true,
      status: PrinterStatus.disconnected,
      statusMessage: 'Disconnected from printer',
    );
  }

  Future<void> updateConfig(PrinterConfig newConfig) async {
    await _service.saveConfig(newConfig);
    state = state.copyWith(
      config: newConfig,
      statusMessage: 'Printer preferences saved',
    );
  }

  Future<bool> testPrint() async {
    state = state.copyWith(statusMessage: 'Sending hardware test page...');
    final success = await _service.printTestReceipt();
    if (success) {
      state = state.copyWith(statusMessage: 'Test receipt sent successfully');
    } else {
      state = state.copyWith(
        statusMessage: 'Test print failed: verify connection',
      );
    }
    return success;
  }
}

final thermalPrinterControllerProvider =
    NotifierProvider<ThermalPrinterController, ThermalPrinterUiState>(
      ThermalPrinterController.new,
    );
