import 'dart:async';

import 'printer_models.dart';

class PrintJobManager {
  PrintJobManager();

  final List<PrintJob> _jobs = [];
  final _cancelledJobIds = <String>{};
  final _jobsController = StreamController<List<PrintJob>>.broadcast();

  List<PrintJob> get jobs => List.unmodifiable(_jobs);
  Stream<List<PrintJob>> get jobsStream => _jobsController.stream;

  PrintJob createJob({
    required String receiptNumber,
    required String fairName,
    required int totalBytes,
  }) {
    final job = PrintJob(
      id: 'job_${DateTime.now().millisecondsSinceEpoch}_${_jobs.length + 1}',
      receiptNumber: receiptNumber,
      fairName: fairName,
      status: PrintJobStatus.pending,
      totalBytes: totalBytes,
      createdAt: DateTime.now(),
    );
    _jobs.insert(0, job);
    _notify();
    return job;
  }

  void updateJobStatus(
    String jobId,
    PrintJobStatus status, {
    String? errorMessage,
  }) {
    final index = _jobs.indexWhere((j) => j.id == jobId);
    if (index != -1) {
      _jobs[index] = _jobs[index].copyWith(
        status: status,
        errorMessage: errorMessage,
      );
      _notify();
    }
  }

  bool isCancelled(String jobId) => _cancelledJobIds.contains(jobId);

  void cancelJob(String jobId) {
    _cancelledJobIds.add(jobId);
    updateJobStatus(
      jobId,
      PrintJobStatus.cancelled,
      errorMessage: 'Cancelled by operator',
    );
  }

  void clearJobs() {
    _jobs.clear();
    _cancelledJobIds.clear();
    _notify();
  }

  void _notify() {
    _jobsController.add(List.unmodifiable(_jobs));
  }

  void dispose() {
    _jobsController.close();
  }
}
