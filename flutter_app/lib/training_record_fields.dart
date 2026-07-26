import 'package:flutter/material.dart';

String? validateDoubleField(String? value) {
  if (value == null || value.isEmpty) return 'Required';
  if (double.tryParse(value) == null) return 'Enter a number';
  return null;
}

String? validateIntField(String? value) {
  if (value == null || value.isEmpty) return 'Required';
  if (int.tryParse(value) == null) return 'Enter a whole number';
  return null;
}

/// The 11 input fields shared by `/predict` and `/stream-data` requests
/// (cpu/memory/disk/network/node metrics, pod lifetime, namespace, event type/message).
class TrainingRecordFields {
  final cpuAllocationEfficiencyController = TextEditingController(text: '0.5');
  final memoryAllocationEfficiencyController = TextEditingController(text: '0.5');
  final diskIoController = TextEditingController(text: '100');
  final networkLatencyController = TextEditingController(text: '20');
  final nodeTemperatureController = TextEditingController(text: '60');
  final nodeCpuUsageController = TextEditingController(text: '50');
  final nodeMemoryUsageController = TextEditingController(text: '50');
  final podLifetimeSecondsController = TextEditingController(text: '3600');

  String namespace = 'default';
  String eventType = 'Normal';
  String eventMessage = 'Started';

  static const namespaces = ['default', 'dev', 'kube-system', 'prod'];
  static const eventTypes = ['Error', 'Normal', 'Warning'];
  static const eventMessages = ['Completed', 'Failed', 'Killed', 'OOMKilled', 'Started'];

  void dispose() {
    cpuAllocationEfficiencyController.dispose();
    memoryAllocationEfficiencyController.dispose();
    diskIoController.dispose();
    networkLatencyController.dispose();
    nodeTemperatureController.dispose();
    nodeCpuUsageController.dispose();
    nodeMemoryUsageController.dispose();
    podLifetimeSecondsController.dispose();
  }

  double get cpuAllocationEfficiency => double.parse(cpuAllocationEfficiencyController.text);
  double get memoryAllocationEfficiency => double.parse(memoryAllocationEfficiencyController.text);
  double get diskIo => double.parse(diskIoController.text);
  double get networkLatency => double.parse(networkLatencyController.text);
  double get nodeTemperature => double.parse(nodeTemperatureController.text);
  double get nodeCpuUsage => double.parse(nodeCpuUsageController.text);
  double get nodeMemoryUsage => double.parse(nodeMemoryUsageController.text);
  int get podLifetimeSeconds => int.parse(podLifetimeSecondsController.text);

  Widget _numberField(String label, TextEditingController controller, {bool isInt = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: TextFormField(
        controller: controller,
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
        keyboardType: TextInputType.numberWithOptions(decimal: !isInt),
        validator: isInt ? validateIntField : validateDoubleField,
      ),
    );
  }

  Widget _dropdown(String label, List<String> options, String value, ValueChanged<String?> onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: DropdownButtonFormField<String>(
        initialValue: value,
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
        items: options.map((o) => DropdownMenuItem(value: o, child: Text(o))).toList(),
        onChanged: onChanged,
      ),
    );
  }

  /// Pass the owning State's `setState` so dropdown changes trigger a rebuild.
  List<Widget> build(void Function(VoidCallback fn) setState) {
    return [
      _numberField('CPU allocation efficiency (0-1)', cpuAllocationEfficiencyController),
      _numberField('Memory allocation efficiency (0-1)', memoryAllocationEfficiencyController),
      _numberField('Disk IO', diskIoController),
      _numberField('Network latency', networkLatencyController),
      _numberField('Node temperature', nodeTemperatureController),
      _numberField('Node CPU usage (%)', nodeCpuUsageController),
      _numberField('Node memory usage (%)', nodeMemoryUsageController),
      _numberField('Pod lifetime (seconds)', podLifetimeSecondsController, isInt: true),
      _dropdown('Namespace', namespaces, namespace, (v) => setState(() => namespace = v!)),
      _dropdown('Event type', eventTypes, eventType, (v) => setState(() => eventType = v!)),
      _dropdown('Event message', eventMessages, eventMessage, (v) => setState(() => eventMessage = v!)),
    ];
  }
}
