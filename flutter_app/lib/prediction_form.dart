import 'package:flutter/material.dart';

import 'api_service.dart';
import 'training_record_fields.dart';

class PredictionFormPage extends StatefulWidget {
  const PredictionFormPage({super.key});

  @override
  State<PredictionFormPage> createState() => _PredictionFormPageState();
}

class _PredictionFormPageState extends State<PredictionFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _fields = TrainingRecordFields();

  bool _isLoading = false;
  String? _errorMessage;
  PredictionResult? _result;

  @override
  void dispose() {
    _fields.dispose();
    super.dispose();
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
        cpuAllocationEfficiency: _fields.cpuAllocationEfficiency,
        memoryAllocationEfficiency: _fields.memoryAllocationEfficiency,
        diskIo: _fields.diskIo,
        networkLatency: _fields.networkLatency,
        nodeTemperature: _fields.nodeTemperature,
        nodeCpuUsage: _fields.nodeCpuUsage,
        nodeMemoryUsage: _fields.nodeMemoryUsage,
        podLifetimeSeconds: _fields.podLifetimeSeconds,
        namespace: _fields.namespace,
        eventType: _fields.eventType,
        eventMessage: _fields.eventMessage,
      );
      setState(() => _result = result);
    } catch (e) {
      setState(() => _errorMessage = e.toString());
    } finally {
      setState(() => _isLoading = false);
    }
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
              ..._fields.build(setState),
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
