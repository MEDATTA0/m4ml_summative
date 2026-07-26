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
