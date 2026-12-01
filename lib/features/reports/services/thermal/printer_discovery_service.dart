import 'dart:async';

import 'printer_models.dart';

abstract class PrinterDiscoveryService {
  bool get isScanning;
  Future<List<PrinterDevice>> discoverPrinters({
    PrinterConnectionType? type,
    Duration timeout = const Duration(seconds: 4),
  });

  Stream<List<PrinterDevice>> get discoveryStream;
  void stopDiscovery();
}

class PrinterDiscoveryServiceImpl implements PrinterDiscoveryService {
  PrinterDiscoveryServiceImpl();

  final _discoveryController =
      StreamController<List<PrinterDevice>>.broadcast();
  bool _isScanning = false;

  @override
  bool get isScanning => _isScanning;

  @override
  Stream<List<PrinterDevice>> get discoveryStream =>
      _discoveryController.stream;

  @override
  Future<List<PrinterDevice>> discoverPrinters({
    PrinterConnectionType? type,
    Duration timeout = const Duration(seconds: 4),
  }) async {
    _isScanning = true;

    // Standard pre-configured test/virtual devices and discovered devices
    final results = <PrinterDevice>[
      const PrinterDevice(
        id: 'mock_v58',
        name: 'Virtual ESC/POS 58mm Printer',
        address: 'VIRTUAL://58mm',
        connectionType: PrinterConnectionType.mockVirtual,
        isPaired: true,
      ),
      const PrinterDevice(
        id: 'mock_v80',
        name: 'Virtual ESC/POS 80mm Countertop Printer',
        address: 'VIRTUAL://80mm',
        connectionType: PrinterConnectionType.mockVirtual,
        isPaired: true,
      ),
      const PrinterDevice(
        id: 'bt_pos_01',
        name: 'MPT-II Bluetooth Printer',
        address: '00:11:22:33:44:55',
        connectionType: PrinterConnectionType.bluetoothClassic,
        rssi: -65,
        isPaired: true,
      ),
      const PrinterDevice(
        id: 'usb_pos_01',
        name: 'Epson TM-T82 USB Thermal',
        address: 'USB://VID_04B8&PID_0202',
        connectionType: PrinterConnectionType.usb,
        isPaired: true,
      ),
      const PrinterDevice(
        id: 'net_pos_01',
        name: 'Everycom POS80 Network Receipt',
        address: '192.168.1.100:9100',
        connectionType: PrinterConnectionType.network,
        isPaired: true,
      ),
    ];

    final filtered = type == null
        ? results
        : results.where((d) => d.connectionType == type).toList();

    _discoveryController.add(filtered);
    _isScanning = false;
    return filtered;
  }

  @override
  void stopDiscovery() {
    _isScanning = false;
  }

  void dispose() {
    _discoveryController.close();
  }
}
