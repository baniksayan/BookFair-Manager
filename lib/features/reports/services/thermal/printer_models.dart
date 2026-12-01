import 'package:flutter/foundation.dart';

/// Connection interface types supported by ESC/POS thermal printers.
enum PrinterConnectionType {
  bluetoothClassic,
  bluetoothBle,
  usb,
  network,
  mockVirtual;

  String get displayName {
    switch (this) {
      case PrinterConnectionType.bluetoothClassic:
        return 'Bluetooth Classic (SPP)';
      case PrinterConnectionType.bluetoothBle:
        return 'Bluetooth Low Energy (BLE)';
      case PrinterConnectionType.usb:
        return 'USB Direct OTG';
      case PrinterConnectionType.network:
        return 'Network / Wi-Fi (Raw 9100)';
      case PrinterConnectionType.mockVirtual:
        return 'Virtual / Simulated Printer';
    }
  }

  static PrinterConnectionType fromString(String? val) {
    switch (val?.toLowerCase()) {
      case 'bluetoothclassic':
      case 'bluetooth_classic':
      case 'spp':
        return PrinterConnectionType.bluetoothClassic;
      case 'bluetoothble':
      case 'bluetooth_ble':
      case 'ble':
        return PrinterConnectionType.bluetoothBle;
      case 'usb':
        return PrinterConnectionType.usb;
      case 'network':
      case 'wifi':
        return PrinterConnectionType.network;
      case 'mockvirtual':
      case 'virtual':
      default:
        return PrinterConnectionType.mockVirtual;
    }
  }
}

/// Standard roll paper dimensions for thermal receipts.
enum PaperWidth {
  mm58(32, 384, '58 mm (Standard Mobile Roll)'),
  mm80(48, 576, '80 mm (Standard Counter Roll)');

  const PaperWidth(this.columnWidth, this.dotWidth, this.displayName);

  /// Number of monospaced character columns available per line.
  final int columnWidth;

  /// Horizontal dots across the printhead.
  final int dotWidth;

  final String displayName;

  static PaperWidth fromString(String? val) {
    if (val == '80' || val == 'mm80' || val == '80mm') return PaperWidth.mm80;
    return PaperWidth.mm58;
  }
}

/// Real-time status of thermal printer connection and transmission.
enum PrinterStatus {
  disconnected,
  scanning,
  connecting,
  connected,
  printing,
  error;

  String get displayName {
    switch (this) {
      case PrinterStatus.disconnected:
        return 'Disconnected';
      case PrinterStatus.scanning:
        return 'Searching for Nearby Printers...';
      case PrinterStatus.connecting:
        return 'Connecting to Printer...';
      case PrinterStatus.connected:
        return 'Connected & Ready';
      case PrinterStatus.printing:
        return 'Printing Receipt...';
      case PrinterStatus.error:
        return 'Connection Error';
    }
  }
}

/// Domain representation of a discovered or connected thermal printer hardware device.
@immutable
class PrinterDevice {
  const PrinterDevice({
    required this.id,
    required this.name,
    required this.address,
    required this.connectionType,
    this.rssi,
    this.isPaired = false,
  });

  final String id;
  final String name;
  final String address;
  final PrinterConnectionType connectionType;
  final int? rssi;
  final bool isPaired;

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'address': address,
    'connectionType': connectionType.name,
    'rssi': rssi,
    'isPaired': isPaired,
  };

  factory PrinterDevice.fromMap(Map<String, dynamic> map) => PrinterDevice(
    id: map['id'] as String? ?? '',
    name: map['name'] as String? ?? 'Thermal Printer',
    address: map['address'] as String? ?? '',
    connectionType: PrinterConnectionType.fromString(
      map['connectionType'] as String?,
    ),
    rssi: map['rssi'] as int?,
    isPaired: map['isPaired'] as bool? ?? false,
  );
}

/// User-configured hardware preferences for receipts and thermal printer output.
@immutable
class PrinterConfig {
  const PrinterConfig({
    this.savedDeviceId,
    this.savedDeviceName,
    this.savedDeviceAddress,
    this.connectionType = PrinterConnectionType.mockVirtual,
    this.paperWidth = PaperWidth.mm58,
    this.enablePaperCut = true,
    this.enableBeep = false,
    this.enableBengaliRaster = true,
    this.feedLines = 3,
    this.characterEncoding = 'CP437',
  });

  final String? savedDeviceId;
  final String? savedDeviceName;
  final String? savedDeviceAddress;
  final PrinterConnectionType connectionType;
  final PaperWidth paperWidth;
  final bool enablePaperCut;
  final bool enableBeep;
  final bool enableBengaliRaster;
  final int feedLines;
  final String characterEncoding;

  PrinterConfig copyWith({
    String? savedDeviceId,
    String? savedDeviceName,
    String? savedDeviceAddress,
    PrinterConnectionType? connectionType,
    PaperWidth? paperWidth,
    bool? enablePaperCut,
    bool? enableBeep,
    bool? enableBengaliRaster,
    int? feedLines,
    String? characterEncoding,
  }) {
    return PrinterConfig(
      savedDeviceId: savedDeviceId ?? this.savedDeviceId,
      savedDeviceName: savedDeviceName ?? this.savedDeviceName,
      savedDeviceAddress: savedDeviceAddress ?? this.savedDeviceAddress,
      connectionType: connectionType ?? this.connectionType,
      paperWidth: paperWidth ?? this.paperWidth,
      enablePaperCut: enablePaperCut ?? this.enablePaperCut,
      enableBeep: enableBeep ?? this.enableBeep,
      enableBengaliRaster: enableBengaliRaster ?? this.enableBengaliRaster,
      feedLines: feedLines ?? this.feedLines,
      characterEncoding: characterEncoding ?? this.characterEncoding,
    );
  }

  Map<String, dynamic> toMap() => {
    'savedDeviceId': savedDeviceId,
    'savedDeviceName': savedDeviceName,
    'savedDeviceAddress': savedDeviceAddress,
    'connectionType': connectionType.name,
    'paperWidth': paperWidth.name,
    'enablePaperCut': enablePaperCut,
    'enableBeep': enableBeep,
    'enableBengaliRaster': enableBengaliRaster,
    'feedLines': feedLines,
    'characterEncoding': characterEncoding,
  };

  factory PrinterConfig.fromMap(Map<String, dynamic> map) => PrinterConfig(
    savedDeviceId: map['savedDeviceId'] as String?,
    savedDeviceName: map['savedDeviceName'] as String?,
    savedDeviceAddress: map['savedDeviceAddress'] as String?,
    connectionType: PrinterConnectionType.fromString(
      map['connectionType'] as String?,
    ),
    paperWidth: PaperWidth.fromString(map['paperWidth'] as String?),
    enablePaperCut: map['enablePaperCut'] as bool? ?? true,
    enableBeep: map['enableBeep'] as bool? ?? false,
    enableBengaliRaster: map['enableBengaliRaster'] as bool? ?? true,
    feedLines: map['feedLines'] as int? ?? 3,
    characterEncoding: map['characterEncoding'] as String? ?? 'CP437',
  );
}

/// Status of an active or queued print spool job.
enum PrintJobStatus {
  pending,
  transmitting,
  completed,
  failed,
  cancelled;

  String get displayName {
    switch (this) {
      case PrintJobStatus.pending:
        return 'Pending';
      case PrintJobStatus.transmitting:
        return 'Printing...';
      case PrintJobStatus.completed:
        return 'Completed';
      case PrintJobStatus.failed:
        return 'Failed';
      case PrintJobStatus.cancelled:
        return 'Cancelled';
    }
  }
}

@immutable
class PrintJob {
  const PrintJob({
    required this.id,
    required this.receiptNumber,
    required this.fairName,
    required this.status,
    required this.totalBytes,
    this.errorMessage,
    required this.createdAt,
  });

  final String id;
  final String receiptNumber;
  final String fairName;
  final PrintJobStatus status;
  final int totalBytes;
  final String? errorMessage;
  final DateTime createdAt;

  PrintJob copyWith({
    String? id,
    String? receiptNumber,
    String? fairName,
    PrintJobStatus? status,
    int? totalBytes,
    String? errorMessage,
    DateTime? createdAt,
  }) {
    return PrintJob(
      id: id ?? this.id,
      receiptNumber: receiptNumber ?? this.receiptNumber,
      fairName: fairName ?? this.fairName,
      status: status ?? this.status,
      totalBytes: totalBytes ?? this.totalBytes,
      errorMessage: errorMessage ?? this.errorMessage,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
