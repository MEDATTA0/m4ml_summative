import 'package:flutter/material.dart';

import 'api_service.dart';

class PredictionFormPage extends StatefulWidget {
  const PredictionFormPage({super.key});

  @override
  State<PredictionFormPage> createState() => _PredictionFormPageState();
}

class _PredictionFormPageState extends State<PredictionFormPage> {
  final _formKey = GlobalKey<FormState>();

  final _cpuAllocationEfficiencyController = TextEditingController(text: '0.5');
  final _memoryAllocationEfficiencyController = TextEditingController(text: '0.5');
  final _diskIoController = TextEditingController(text: '100');
  final _networkLatencyController = TextEditingController(text: '20');
  final _nodeTemperatureController = TextEditingController(text: '60');
  final _nodeCpuUsageController = TextEditingController(text: '50');
  final _nodeMemoryUsageController = TextEditingController(text: '50');
  final _podLifetimeSecondsController = TextEditingController(text: '3600');

  String _namespace = 'default';
  String _eventType = 'Normal';
  String _eventMessage = 'Started';

  bool _isLoading = false;
  String? _errorMessage;
  PredictionResult? _result;

  static const _namespaces = ['default', 'dev', 'kube-system', 'prod'];
  static const _eventTypes = ['Error', 'Normal', 'Warning'];
  static const _eventMessages = ['Completed', 'Failed', 'Killed', 'OOMKilled', 'Started'];

  @override
  void dispose() {
    _cpuAllocationEfficiencyController.dispose();
    _memoryAllocationEfficiencyController.dispose();
    _diskIoController.dispose();
    _networkLatencyController.dispose();
    _nodeTemperatureController.dispose();
    _nodeCpuUsageController.dispose();
    _nodeMemoryUsageController.dispose();
    _podLifetimeSecondsController.dispose();
    super.dispose();
  }

  String? _validateDouble(String? value) {
    if (value == null || value.isEmpty) return 'Required';
    if (double.tryParse(value) == null) return 'Enter a number';
    return null;
  }

  String? _validateInt(String? value) {
    if (value == null || value.isEmpty) return 'Required';
    if (int.tryParse(value) == null) return 'Enter a whole number';
    return null;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _result = null;
    });

    try {
      final result = await predict(
        cpuAllocationEfficiency: double.parse(_cpuAllocationEfficiencyController.text),
        memoryAllocationEfficiency: double.parse(_memoryAllocationEfficiencyController.text),
        diskIo: double.parse(_diskIoController.text),
        networkLatency: double.parse(_networkLatencyController.text),
        nodeTemperature: double.parse(_nodeTemperatureController.text),
        nodeCpuUsage: double.parse(_nodeCpuUsageController.text),
        nodeMemoryUsage: double.parse(_nodeMemoryUsageController.text),
        podLifetimeSeconds: int.parse(_podLifetimeSecondsController.text),
        namespace: _namespace,
        eventType: _eventType,
        eventMessage: _eventMessage,
      );
      setState(() => _result = result);
    } catch (e) {
      setState(() => _errorMessage = e.toString());
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Widget _numberField(String label, TextEditingController controller, {bool isInt = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: TextFormField(
        controller: controller,
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
        keyboardType: TextInputType.numberWithOptions(decimal: !isInt),
        validator: isInt ? _validateInt : _validateDouble,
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kubernetes Scaling Predictor')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _numberField('CPU allocation efficiency (0-1)', _cpuAllocationEfficiencyController),
              _numberField('Memory allocation efficiency (0-1)', _memoryAllocationEfficiencyController),
              _numberField('Disk IO', _diskIoController),
              _numberField('Network latency', _networkLatencyController),
              _numberField('Node temperature', _nodeTemperatureController),
              _numberField('Node CPU usage (%)', _nodeCpuUsageController),
              _numberField('Node memory usage (%)', _nodeMemoryUsageController),
              _numberField('Pod lifetime (seconds)', _podLifetimeSecondsController, isInt: true),
              _dropdown('Namespace', _namespaces, _namespace, (v) => setState(() => _namespace = v!)),
              _dropdown('Event type', _eventTypes, _eventType, (v) => setState(() => _eventType = v!)),
              _dropdown('Event message', _eventMessages, _eventMessage, (v) => setState(() => _eventMessage = v!)),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _isLoading ? null : _submit,
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Predict'),
              ),
              const SizedBox(height: 16),
              if (_errorMessage != null)
                Card(
                  color: Theme.of(context).colorScheme.errorContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      _errorMessage!,
                      style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer),
                    ),
                  ),
                ),
              if (_result != null)
                Card(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _result!.scalingEvent ? 'Scaling event predicted' : 'No scaling event predicted',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        Text('Confidence: ${(_result!.probability * 100).toStringAsFixed(1)}%'),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
