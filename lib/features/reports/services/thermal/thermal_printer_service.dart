import 'dart:async';
import 'dart:typed_data';

import '../../domain/models/report_data_models.dart';
import 'esc_pos_receipt_formatter.dart';
import 'print_job_manager.dart';
import 'printer_connection_service.dart';
import 'printer_discovery_service.dart';
import 'printer_models.dart';
import 'printer_settings_repository.dart';

class ThermalPrinterService {
  ThermalPrinterService({
    PrinterDiscoveryService? discoveryService,
    PrinterConnectionService? connectionService,
    PrinterSettingsRepository? settingsRepository,
    EscPosReceiptFormatter? formatter,
    PrintJobManager? jobManager,
  }) : discoveryService = discoveryService ?? PrinterDiscoveryServiceImpl(),
       connectionService = connectionService ?? PrinterConnectionServiceImpl(),
       settingsRepository =
           settingsRepository ?? const PrinterSettingsRepositoryImpl(),
       formatter = formatter ?? const EscPosReceiptFormatter(),
       jobManager = jobManager ?? PrintJobManager();

  final PrinterDiscoveryService discoveryService;
  final PrinterConnectionService connectionService;
  final PrinterSettingsRepository settingsRepository;
  final EscPosReceiptFormatter formatter;
  final PrintJobManager jobManager;

  Stream<PrinterStatus> get statusStream => connectionService.statusStream;
  PrinterStatus get status => connectionService.status;
  PrinterDevice? get connectedDevice => connectionService.connectedDevice;
  Uint8List? get lastTransmittedBytes => connectionService.lastTransmittedBytes;

  Future<PrinterConfig> getConfig() => settingsRepository.getPrinterConfig();

  Future<void> saveConfig(PrinterConfig config) =>
      settingsRepository.savePrinterConfig(config);

  Future<List<PrinterDevice>> scanPrinters({PrinterConnectionType? type}) =>
      discoveryService.discoverPrinters(type: type);

  Future<bool> connect(PrinterDevice device) async {
    final success = await connectionService.connect(device);
    if (success) {
      final config = await getConfig();
      await saveConfig(
        config.copyWith(
          savedDeviceId: device.id,
          savedDeviceName: device.name,
          savedDeviceAddress: device.address,
          connectionType: device.connectionType,
        ),
      );
    }
    return success;
  }

  Future<void> disconnect() => connectionService.disconnect();

  /// Prints a sales receipt, tracking a print job and respecting printer configuration.
  Future<bool> printSaleReceipt(
    ReceiptReportData receipt, {
    bool isDuplicate = false,
  }) async {
    final config = await getConfig();
    final bytes = formatter.formatSaleReceipt(
      receipt: receipt,
      config: config,
      isDuplicate: isDuplicate,
    );

    final job = jobManager.createJob(
      receiptNumber: receipt.receipt.receiptNumber,
      fairName: receipt.fair.name,
      totalBytes: bytes.length,
    );

    if (jobManager.isCancelled(job.id)) {
      return false;
    }

    jobManager.updateJobStatus(job.id, PrintJobStatus.transmitting);

    // If no printer is currently connected, attempt auto-connecting to saved or virtual printer
    if (connectionService.status != PrinterStatus.connected) {
      final autoDevice = PrinterDevice(
        id: config.savedDeviceId ?? 'mock_v58',
        name: config.savedDeviceName ?? 'Virtual ESC/POS 58mm Printer',
        address: config.savedDeviceAddress ?? 'VIRTUAL://58mm',
        connectionType: config.connectionType,
      );
      final connected = await connectionService.connect(autoDevice);
      if (!connected) {
        jobManager.updateJobStatus(
          job.id,
          PrintJobStatus.failed,
          errorMessage: 'Printer not connected and auto-connect failed',
        );
        return false;
      }
    }

    final sent = await connectionService.sendBytes(bytes);
    if (sent) {
      jobManager.updateJobStatus(job.id, PrintJobStatus.completed);
      return true;
    } else {
      jobManager.updateJobStatus(
        job.id,
        PrintJobStatus.failed,
        errorMessage: 'Failed to transmit ESC/POS bytes to printer hardware',
      );
      return false;
    }
  }

  /// Prints a refund credit note voucher.
  Future<bool> printRefundReceipt(
    ReceiptReportData refund, {
    bool isDuplicate = false,
  }) async {
    final config = await getConfig();
    final bytes = formatter.formatRefundReceipt(
      refund: refund,
      config: config,
      isDuplicate: isDuplicate,
    );

    final job = jobManager.createJob(
      receiptNumber: refund.receipt.receiptNumber,
      fairName: refund.fair.name,
      totalBytes: bytes.length,
    );

    jobManager.updateJobStatus(job.id, PrintJobStatus.transmitting);

    if (connectionService.status != PrinterStatus.connected) {
      final autoDevice = PrinterDevice(
        id: config.savedDeviceId ?? 'mock_v58',
        name: config.savedDeviceName ?? 'Virtual ESC/POS 58mm Printer',
        address: config.savedDeviceAddress ?? 'VIRTUAL://58mm',
        connectionType: config.connectionType,
      );
      final connected = await connectionService.connect(autoDevice);
      if (!connected) {
        jobManager.updateJobStatus(
          job.id,
          PrintJobStatus.failed,
          errorMessage: 'Printer not connected',
        );
        return false;
      }
    }

    final sent = await connectionService.sendBytes(bytes);
    if (sent) {
      jobManager.updateJobStatus(job.id, PrintJobStatus.completed);
      return true;
    } else {
      jobManager.updateJobStatus(
        job.id,
        PrintJobStatus.failed,
        errorMessage: 'Failed to transmit refund voucher bytes',
      );
      return false;
    }
  }

  /// Prints a hardware test page.
  Future<bool> printTestReceipt() async {
    final config = await getConfig();
    final bytes = formatter.formatTestReceipt(config: config);

    if (connectionService.status != PrinterStatus.connected) {
      final autoDevice = PrinterDevice(
        id: config.savedDeviceId ?? 'mock_v58',
        name: config.savedDeviceName ?? 'Virtual ESC/POS 58mm Printer',
        address: config.savedDeviceAddress ?? 'VIRTUAL://58mm',
        connectionType: config.connectionType,
      );
      await connectionService.connect(autoDevice);
    }

    return connectionService.sendBytes(bytes);
  }
}
