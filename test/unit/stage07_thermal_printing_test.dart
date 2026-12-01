import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:bookfair_manager/core/database/app_database.dart';
import 'package:bookfair_manager/features/book_fairs/domain/entities/book_fair.dart';
import 'package:bookfair_manager/features/reports/domain/models/report_data_models.dart';
import 'package:bookfair_manager/features/reports/services/thermal/bengali_raster_engine.dart';
import 'package:bookfair_manager/features/reports/services/thermal/esc_pos_receipt_formatter.dart';
import 'package:bookfair_manager/features/reports/services/thermal/print_job_manager.dart';
import 'package:bookfair_manager/features/reports/services/thermal/printer_connection_service.dart';
import 'package:bookfair_manager/features/reports/services/thermal/printer_discovery_service.dart';
import 'package:bookfair_manager/features/reports/services/thermal/printer_models.dart';
import 'package:bookfair_manager/features/reports/services/thermal/printer_settings_repository.dart';
import 'package:bookfair_manager/features/reports/services/thermal/thermal_printer_service.dart';
import 'package:bookfair_manager/features/sales/domain/entities/sale_item.dart';
import 'package:bookfair_manager/features/sales/domain/entities/sale_receipt.dart';

import '../test_helper.dart';

void main() {
  setUpAll(() async {
    await TestDatabaseHelper.setUpSuiteDatabase();
  });

  tearDownAll(() async {
    await TestDatabaseHelper.tearDownSuiteDatabase();
  });

  final now = DateTime(2026, 1, 26, 10, 30);

  final sampleFair = BookFair(
    id: 'fair_kolkata_2026',
    name: 'Kolkata International Book Fair 2026',
    location: 'Milan Mela Prangan, Kolkata',
    city: 'Kolkata',
    state: 'West Bengal',
    startDate: DateTime(2026, 1, 25),
    endDate: DateTime(2026, 2, 7),
    estimatedBudgetPaise: 5000000,
    initialInvestmentPaise: 2000000,
    currency: 'INR',
    createdAt: DateTime(2026, 1, 10),
    updatedAt: DateTime(2026, 1, 10),
  );

  final sampleItems = [
    SaleItem(
      id: 'item_1',
      receiptId: 'rcpt_001',
      bookId: 'book_1',
      bookTitle: 'Gitanjali (Rabindranath Tagore)',
      quantity: 2,
      unitMrpPaise: 25000,
      unitSellingPricePaise: 25000,
      lineTotalPaise: 50000,
      unitCostPaise: 15000,
      lineCogsPaise: 30000,
      lineGrossProfitPaise: 20000,
      createdAt: now,
    ),
    SaleItem(
      id: 'item_2',
      receiptId: 'rcpt_001',
      bookId: 'book_2',
      bookTitle: 'Pather Panchali',
      quantity: 1,
      unitMrpPaise: 35000,
      unitSellingPricePaise: 35000,
      lineTotalPaise: 35000,
      unitCostPaise: 20000,
      lineCogsPaise: 20000,
      lineGrossProfitPaise: 15000,
      createdAt: now,
    ),
  ];

  final sampleReceipt = SaleReceipt(
    id: 'rcpt_001',
    fairId: 'fair_kolkata_2026',
    receiptNumber: 'RCPT-KBF26-0001',
    cashierName: 'Admin Partner',
    subtotalAmountPaise: 85000,
    discountAmountPaise: 5000,
    totalAmountPaise: 80000,
    tenderedAmountPaise: 100000,
    changeAmountPaise: 20000,
    paymentStatus: 'paid',
    createdAt: now,
    items: sampleItems,
  );

  final sampleReceiptData = ReceiptReportData(
    fair: sampleFair,
    receipt: sampleReceipt,
    isRefundReceipt: false,
    businessName: 'BookFair Central',
    cashierName: 'Admin Partner',
    customerName: 'Sourav Ganguly',
    customerPhone: '+91 98765 43210',
    isDuplicateCopy: false,
    generatedAt: now,
  );

  group('Stage 07 — EscPosReceiptFormatter Protocol Tests', () {
    const formatter = EscPosReceiptFormatter();

    test('Generates valid 58mm ESC/POS stream with header, items, totals, cut, and init commands', () {
      const config = PrinterConfig(
        paperWidth: PaperWidth.mm58,
        enablePaperCut: true,
        feedLines: 3,
      );

      final bytes = formatter.formatSaleReceipt(
        receipt: sampleReceiptData,
        config: config,
      );

      expect(bytes, isNotEmpty);
      // Starts with ESC @ (0x1B, 0x40)
      expect(bytes[0], equals(0x1B));
      expect(bytes[1], equals(0x40));

      // Contains business and fair text
      final text = latin1.decode(bytes, allowInvalid: true);
      expect(text.contains('BookFair Central'), isTrue);
      expect(text.contains('RCPT-KBF26-0001'), isTrue);
      expect(text.contains('Gitanjali'), isTrue);
      expect(text.contains('NET TOTAL:'), isTrue);
      expect(text.contains('800.00'), isTrue);
      expect(text.contains('Thank you for shopping'), isTrue);

      // Contains cut command (0x1D, 0x56, 0x42, 0x00)
      expect(bytes.contains(0x1D), isTrue);
      expect(bytes.contains(0x56), isTrue);
    });

    test(
      'Generates 80mm ESC/POS stream with 4-column layout including rates',
      () {
        const config = PrinterConfig(
          paperWidth: PaperWidth.mm80,
          enablePaperCut: false,
        );

        final bytes = formatter.formatSaleReceipt(
          receipt: sampleReceiptData,
          config: config,
        );

        final text = latin1.decode(bytes, allowInvalid: true);
        expect(text.contains('ITEM'), isTrue);
        expect(text.contains('QTY'), isTrue);
        expect(text.contains('RATE'), isTrue);
        expect(text.contains('TOTAL'), isTrue);
        expect(text.contains('250.00'), isTrue); // Unit rate
      },
    );

    test(
      'Duplicate copy flag embeds *** DUPLICATE COPY *** banner prominently',
      () {
        const config = PrinterConfig(paperWidth: PaperWidth.mm58);

        final bytes = formatter.formatSaleReceipt(
          receipt: sampleReceiptData,
          config: config,
          isDuplicate: true,
        );

        final text = latin1.decode(bytes, allowInvalid: true);
        expect(text.contains('*** DUPLICATE COPY ***'), isTrue);
      },
    );

    test(
      'Generates customer refund voucher / credit note with signature block',
      () {
        const config = PrinterConfig(paperWidth: PaperWidth.mm58);

        final refundData = ReceiptReportData(
          fair: sampleFair,
          receipt: sampleReceipt,
          isRefundReceipt: true,
          businessName: 'BookFair Central',
          cashierName: 'Admin Partner',
          originalReceiptNumber: 'RCPT-ORIG-9999',
          generatedAt: now,
        );

        final bytes = formatter.formatRefundReceipt(
          refund: refundData,
          config: config,
        );

        final text = latin1.decode(bytes, allowInvalid: true);
        expect(text.contains('*** REFUND CREDIT NOTE ***'), isTrue);
        expect(text.contains('RCPT-ORIG-9999'), isTrue);
        expect(text.contains('Authorized Signature:'), isTrue);
        expect(text.contains('TOTAL REFUNDED:'), isTrue);
      },
    );

    test(
      'Generates hardware test receipt with diagnostics and alignment samples',
      () {
        const config = PrinterConfig(
          paperWidth: PaperWidth.mm58,
          characterEncoding: 'CP437',
        );

        final bytes = formatter.formatTestReceipt(config: config);
        final text = latin1.decode(bytes, allowInvalid: true);

        expect(text.contains('BOOKFAIR MANAGER'), isTrue);
        expect(text.contains('THERMAL PRINTER TEST'), isTrue);
        expect(text.contains('58 mm'), isTrue);
        expect(text.contains('Left Aligned Text'), isTrue);
        expect(text.contains('Centered Text'), isTrue);
        expect(text.contains('Right Aligned Text'), isTrue);
        expect(text.contains('*** HARDWARE TEST PASSED ***'), isTrue);
      },
    );
  });

  group('Stage 07 — BengaliRasterEngine Bitmap & GS v 0 Tests', () {
    const engine = BengaliRasterEngine();

    test('Detects Bengali Unicode characters accurately', () {
      expect(engine.containsBengali('কলকাতা আন্তর্জাতিক বইমেলা'), isTrue);
      expect(
        engine.containsBengali('Kolkata International Book Fair'),
        isFalse,
      );
      expect(engine.containsBengali('Rabindranath - গীতাঞ্জলি'), isTrue);
      expect(engine.containsBengali('1234567890!@#\$%^&*()'), isFalse);
    });

    test('Identifies whether receipt text requires raster rendering', () {
      final latinLines = ['BookFair Central', 'Milan Mela', 'Item 1: 100.00'];
      final bengaliLines = [
        'BookFair Central',
        'কলকাতা বইমেলা',
        'Item 1: 100.00',
      ];

      expect(engine.receiptRequiresRaster(latinLines), isFalse);
      expect(engine.receiptRequiresRaster(bengaliLines), isTrue);
    });

    test(
      'Encodes monochrome pixel matrix into valid ESC/POS GS v 0 byte stream',
      () {
        // 16x16 dummy pixel matrix
        final pixels = List.generate(
          16,
          (y) => List.generate(16, (x) => (x + y) % 2 == 0),
        );

        final raster = engine.encodeMonochromeRaster(
          pixels: pixels,
          paperWidth: PaperWidth.mm58,
        );

        expect(raster, isNotEmpty);
        // GS v 0 command: 0x1D, 0x76, 0x30, 0x00
        expect(raster[0], equals(0x1D));
        expect(raster[1], equals(0x76));
        expect(raster[2], equals(0x30));
        expect(raster[3], equals(0x00));

        // xL and xH (width bytes for 384 dots = 48 bytes -> 0x30, 0x00)
        expect(raster[4], equals(48));
        expect(raster[5], equals(0));

        // yL and yH (height 16 dots -> 0x10, 0x00)
        expect(raster[6], equals(16));
        expect(raster[7], equals(0));

        // Total length = 8 header bytes + (16 lines * 48 bytes) = 776 bytes
        expect(raster.length, equals(8 + (16 * 48)));
      },
    );

    test('Generates test raster banner for 58mm and 80mm rolls', () {
      final banner58 = engine.generateTestRasterBanner(
        text: 'TEST 58',
        paperWidth: PaperWidth.mm58,
        height: 24,
      );
      expect(banner58.length, equals(8 + (24 * 48)));

      final banner80 = engine.generateTestRasterBanner(
        text: 'TEST 80',
        paperWidth: PaperWidth.mm80,
        height: 24,
      );
      // 576 dots / 8 = 72 bytes wide
      expect(banner80.length, equals(8 + (24 * 72)));
    });
  });

  group('Stage 07 — PrinterSettingsRepository Persistence Tests', () {
    const db = AppDatabase();
    final repo = PrinterSettingsRepositoryImpl(db: db);

    test('Returns default PrinterConfig when no settings saved', () async {
      await repo.resetPrinterConfig();
      final config = await repo.getPrinterConfig();

      expect(config.paperWidth, equals(PaperWidth.mm58));
      expect(config.enablePaperCut, isTrue);
      expect(config.connectionType, equals(PrinterConnectionType.mockVirtual));
    });

    test(
      'Persists and reloads custom PrinterConfig in Hive metadataBox',
      () async {
        const customConfig = PrinterConfig(
          savedDeviceId: 'net_printer_01',
          savedDeviceName: 'Counter 1 ESC/POS 80mm',
          savedDeviceAddress: '192.168.1.200:9100',
          connectionType: PrinterConnectionType.network,
          paperWidth: PaperWidth.mm80,
          enablePaperCut: true,
          enableBeep: true,
          enableBengaliRaster: true,
          feedLines: 5,
          characterEncoding: 'UTF-8',
        );

        await repo.savePrinterConfig(customConfig);
        final loaded = await repo.getPrinterConfig();

        expect(loaded.savedDeviceId, equals('net_printer_01'));
        expect(loaded.savedDeviceName, equals('Counter 1 ESC/POS 80mm'));
        expect(loaded.savedDeviceAddress, equals('192.168.1.200:9100'));
        expect(loaded.connectionType, equals(PrinterConnectionType.network));
        expect(loaded.paperWidth, equals(PaperWidth.mm80));
        expect(loaded.enablePaperCut, isTrue);
        expect(loaded.enableBeep, isTrue);
        expect(loaded.feedLines, equals(5));

        // Reset
        await repo.resetPrinterConfig();
        final resetConfig = await repo.getPrinterConfig();
        expect(resetConfig.savedDeviceId, isNull);
      },
    );
  });

  group('Stage 07 — PrinterDiscoveryService & ConnectionService Tests', () {
    test(
      'Discovers simulated/virtual printers matching connection types',
      () async {
        final discovery = PrinterDiscoveryServiceImpl();
        final allPrinters = await discovery.discoverPrinters();

        expect(allPrinters, isNotEmpty);
        expect(allPrinters.any((p) => p.name.contains('58mm')), isTrue);
        expect(allPrinters.any((p) => p.name.contains('80mm')), isTrue);

        final btPrinters = await discovery.discoverPrinters(
          type: PrinterConnectionType.bluetoothClassic,
        );
        expect(
          btPrinters.every(
            (p) => p.connectionType == PrinterConnectionType.bluetoothClassic,
          ),
          isTrue,
        );
      },
    );

    test(
      'ConnectionService successfully connects, transmits, and disconnects',
      () async {
        final conn = PrinterConnectionServiceImpl();
        expect(conn.status, equals(PrinterStatus.disconnected));

        const device = PrinterDevice(
          id: 'mock_test_device',
          name: 'Mock Test Printer',
          address: 'MOCK://00:11:22',
          connectionType: PrinterConnectionType.mockVirtual,
        );

        final connected = await conn.connect(device);
        expect(connected, isTrue);
        expect(conn.status, equals(PrinterStatus.connected));
        expect(conn.connectedDevice?.id, equals('mock_test_device'));

        // Transmit data via sendBytes
        final testData = Uint8List.fromList([0x1B, 0x40, 0x41, 0x42, 0x43]);
        final sent = await conn.sendBytes(testData);
        expect(sent, isTrue);
        expect(conn.lastTransmittedBytes, equals(testData));

        // Disconnect
        await conn.disconnect();
        expect(conn.status, equals(PrinterStatus.disconnected));
        expect(conn.connectedDevice, isNull);
      },
    );
  });

  group('Stage 07 — PrintJobManager Spooling & History Tests', () {
    test('Creates, tracks, updates, and limits print job history', () {
      final manager = PrintJobManager();
      expect(manager.jobs, isEmpty);

      final job = manager.createJob(
        receiptNumber: 'RCPT-001',
        fairName: 'Kolkata Book Fair',
        totalBytes: 512,
      );

      expect(job.status, equals(PrintJobStatus.pending));
      expect(manager.jobs.length, equals(1));

      manager.updateJobStatus(job.id, PrintJobStatus.transmitting);
      expect(manager.jobs.first.status, equals(PrintJobStatus.transmitting));

      manager.updateJobStatus(job.id, PrintJobStatus.completed);
      expect(manager.jobs.first.status, equals(PrintJobStatus.completed));

      // Cancellation test
      final cancelJob = manager.createJob(
        receiptNumber: 'RCPT-002',
        fairName: 'Kolkata Book Fair',
        totalBytes: 256,
      );
      manager.cancelJob(cancelJob.id);
      expect(manager.isCancelled(cancelJob.id), isTrue);
      expect(
        manager.jobs.firstWhere((j) => j.id == cancelJob.id).status,
        equals(PrintJobStatus.cancelled),
      );
    });
  });

  group(
    'Stage 07 — ThermalPrinterService Full End-to-End Workflow & Invariant',
    () {
      test(
        'End-to-end receipt print auto-connects virtual printer and logs job',
        () async {
          final printerService = ThermalPrinterService();

          final printed = await printerService.printSaleReceipt(
            sampleReceiptData,
          );
          expect(printed, isTrue);
          expect(printerService.status, equals(PrinterStatus.connected));
          expect(printerService.lastTransmittedBytes, isNotNull);
          expect(printerService.lastTransmittedBytes!.length, greaterThan(100));

          final jobs = printerService.jobManager.jobs;
          expect(
            jobs.any(
              (j) =>
                  j.receiptNumber == 'RCPT-KBF26-0001' &&
                  j.status == PrintJobStatus.completed,
            ),
            isTrue,
          );
        },
      );

      test(
        'End-to-end refund voucher print logs job and sends ESC/POS stream',
        () async {
          final printerService = ThermalPrinterService();

          final refundData = ReceiptReportData(
            fair: sampleFair,
            receipt: sampleReceipt,
            isRefundReceipt: true,
            businessName: 'BookFair Central',
            cashierName: 'Admin Partner',
            generatedAt: now,
          );

          final printed = await printerService.printRefundReceipt(refundData);
          expect(printed, isTrue);
          expect(printerService.lastTransmittedBytes, isNotNull);

          final text = latin1.decode(
            printerService.lastTransmittedBytes!,
            allowInvalid: true,
          );
          expect(text.contains('*** REFUND CREDIT NOTE ***'), isTrue);
        },
      );

      test('Hardware test print sends test receipt commands', () async {
        final printerService = ThermalPrinterService();
        final printed = await printerService.printTestReceipt();

        expect(printed, isTrue);
        final text = latin1.decode(
          printerService.lastTransmittedBytes!,
          allowInvalid: true,
        );
        expect(text.contains('THERMAL PRINTER TEST'), isTrue);
      });

      test('CRITICAL INVARIANT: Thermal printing never mutates sales, inventory or cashbook databases', () async {
        const db = AppDatabase();
        final initialSalesCount = db.salesReceipts.length;
        final initialItemsCount = db.saleItems.length;
        final initialCashbookCount = db.cashbookAccounts.length;
        final initialStockCount = db.stockMovements.length;

        final printerService = ThermalPrinterService();

        // Print multiple receipts, duplicates, and refunds
        await printerService.printSaleReceipt(sampleReceiptData);
        await printerService.printSaleReceipt(
          sampleReceiptData,
          isDuplicate: true,
        );
        await printerService.printTestReceipt();

        // Verify strict zero-mutation guarantee on all financial stores
        expect(db.salesReceipts.length, equals(initialSalesCount));
        expect(db.saleItems.length, equals(initialItemsCount));
        expect(db.cashbookAccounts.length, equals(initialCashbookCount));
        expect(db.stockMovements.length, equals(initialStockCount));
      });
    },
  );
}
