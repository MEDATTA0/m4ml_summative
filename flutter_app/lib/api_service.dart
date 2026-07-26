import 'dart:convert';

import 'package:http/http.dart' as http;

const String apiBaseUrl = 'https://m4ml-summative.onrender.com';

class PredictionResult {
  final bool scalingEvent;
  final double probability;

  PredictionResult({required this.scalingEvent, required this.probability});

  factory PredictionResult.fromJson(Map<String, dynamic> json) {
    return PredictionResult(
      scalingEvent: json['scaling_event'] as bool,
      probability: (json['probability'] as num).toDouble(),
    );
  }
}

Future<PredictionResult> predict({
  required double cpuAllocationEfficiency,
  required double memoryAllocationEfficiency,
  required double diskIo,
  required double networkLatency,
  required double nodeTemperature,
  required double nodeCpuUsage,
  required double nodeMemoryUsage,
  required int podLifetimeSeconds,
  required String namespace,
  required String eventType,
  required String eventMessage,
}) async {
  final response = await http.post(
    Uri.parse('$apiBaseUrl/predict'),
    headers: {'Content-Type': 'application/json'},
    body: jsonEncode({
      'cpu_allocation_efficiency': cpuAllocationEfficiency,
      'memory_allocation_efficiency': memoryAllocationEfficiency,
      'disk_io': diskIo,
      'network_latency': networkLatency,
      'node_temperature': nodeTemperature,
      'node_cpu_usage': nodeCpuUsage,
      'node_memory_usage': nodeMemoryUsage,
      'pod_lifetime_seconds': podLifetimeSeconds,
      'namespace': namespace,
      'event_type': eventType,
      'event_message': eventMessage,
    }),
  );

  if (response.statusCode != 200) {
    throw Exception('Prediction failed (${response.statusCode}): ${response.body}');
  }

  return PredictionResult.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
}

class StreamDataResponse {
  final String message;
  final int buffered;
  final int threshold;

  StreamDataResponse({required this.message, required this.buffered, required this.threshold});

  factory StreamDataResponse.fromJson(Map<String, dynamic> json) {
    return StreamDataResponse(
      message: json['message'] as String,
      buffered: json['buffered'] as int,
      threshold: json['threshold'] as int,
    );
  }
}

Future<StreamDataResponse> streamData({
  required double cpuAllocationEfficiency,
  required double memoryAllocationEfficiency,
  required double diskIo,
  required double networkLatency,
  required double nodeTemperature,
  required double nodeCpuUsage,
  required double nodeMemoryUsage,
  required int podLifetimeSeconds,
  required String namespace,
  required String eventType,
  required String eventMessage,
  required bool scalingEvent,
}) async {
  final response = await http.post(
    Uri.parse('$apiBaseUrl/stream-data'),
    headers: {'Content-Type': 'application/json'},
    body: jsonEncode({
      'cpu_allocation_efficiency': cpuAllocationEfficiency,
      'memory_allocation_efficiency': memoryAllocationEfficiency,
      'disk_io': diskIo,
      'network_latency': networkLatency,
      'node_temperature': nodeTemperature,
      'node_cpu_usage': nodeCpuUsage,
      'node_memory_usage': nodeMemoryUsage,
      'pod_lifetime_seconds': podLifetimeSeconds,
      'namespace': namespace,
      'event_type': eventType,
      'event_message': eventMessage,
      'scaling_event': scalingEvent,
    }),
  );

  if (response.statusCode != 200) {
    throw Exception('Stream data failed (${response.statusCode}): ${response.body}');
  }

  return StreamDataResponse.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
}

class RetrainStatus {
  final String state;
  final String? startedAt;
  final String? completedAt;
  final int rows;
  final int nEstimators;
  final double? trainAccuracy;
  final String? error;

  RetrainStatus({
    required this.state,
    required this.startedAt,
    required this.completedAt,
    required this.rows,
    required this.nEstimators,
    required this.trainAccuracy,
    required this.error,
  });

  factory RetrainStatus.fromJson(Map<String, dynamic> json) {
    return RetrainStatus(
      state: json['state'] as String,
      startedAt: json['started_at'] as String?,
      completedAt: json['completed_at'] as String?,
      rows: json['rows'] as int,
      nEstimators: json['n_estimators'] as int,
      trainAccuracy: (json['train_accuracy'] as num?)?.toDouble(),
      error: json['error'] as String?,
    );
  }
}

Future<RetrainStatus> fetchRetrainStatus() async {
  final response = await http.get(Uri.parse('$apiBaseUrl/retrain/status'));

  if (response.statusCode != 200) {
    throw Exception('Fetching retrain status failed (${response.statusCode}): ${response.body}');
  }

  return RetrainStatus.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
}
