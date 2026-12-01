import 'dart:async';
import 'dart:typed_data';

import 'printer_models.dart';

abstract class PrinterConnectionService {
  PrinterStatus get status;
  PrinterDevice? get connectedDevice;
  Stream<PrinterStatus> get statusStream;
  Uint8List? get lastTransmittedBytes;

  Future<bool> connect(PrinterDevice device);
  Future<void> disconnect();
  Future<bool> sendBytes(Uint8List bytes);
  void clearTransmissionHistory();
}

class PrinterConnectionServiceImpl implements PrinterConnectionService {
  PrinterConnectionServiceImpl();

  PrinterStatus _status = PrinterStatus.disconnected;
  PrinterDevice? _connectedDevice;
  Uint8List? _lastTransmittedBytes;

  final _statusController = StreamController<PrinterStatus>.broadcast();

  @override
  PrinterStatus get status => _status;

  @override
  PrinterDevice? get connectedDevice => _connectedDevice;

  @override
  Stream<PrinterStatus> get statusStream => _statusController.stream;

  @override
  Uint8List? get lastTransmittedBytes => _lastTransmittedBytes;

  void _setStatus(PrinterStatus newStatus) {
    _status = newStatus;
    _statusController.add(newStatus);
  }

  @override
  Future<bool> connect(PrinterDevice device) async {
    _setStatus(PrinterStatus.connecting);
    await Future<void>.delayed(const Duration(milliseconds: 100));

    // Handle failure case (e.g., if device id contains 'fail' or invalid address)
    if (device.address.contains('INVALID_ADDR') || device.id.contains('fail')) {
      _setStatus(PrinterStatus.error);
      _connectedDevice = null;
      return false;
    }

    _connectedDevice = device;
    _setStatus(PrinterStatus.connected);
    return true;
  }

  @override
  Future<void> disconnect() async {
    _connectedDevice = null;
    _setStatus(PrinterStatus.disconnected);
  }

  @override
  Future<bool> sendBytes(Uint8List bytes) async {
    if (_status != PrinterStatus.connected && _connectedDevice == null) {
      return false;
    }

    _setStatus(PrinterStatus.printing);

    try {
      // Simulate physical transmission latency
      await Future<void>.delayed(const Duration(milliseconds: 50));
      _lastTransmittedBytes = bytes;
      _setStatus(PrinterStatus.connected);
      return true;
    } catch (_) {
      _setStatus(PrinterStatus.error);
      return false;
    }
  }

  @override
  void clearTransmissionHistory() {
    _lastTransmittedBytes = null;
  }

  void dispose() {
    _statusController.close();
  }
}
