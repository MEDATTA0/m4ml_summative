import 'package:flutter/material.dart';

import 'api_service.dart';
import 'training_record_fields.dart';

class StreamDataPage extends StatefulWidget {
  const StreamDataPage({super.key});

  @override
  State<StreamDataPage> createState() => _StreamDataPageState();
}

class _StreamDataPageState extends State<StreamDataPage> {
  final _formKey = GlobalKey<FormState>();
  final _fields = TrainingRecordFields();

  bool _scalingEvent = false;

  bool _isSubmitting = false;
  String? _errorMessage;
  StreamDataResponse? _result;

  RetrainStatus? _retrainStatus;
  String? _retrainStatusError;

  @override
  void initState() {
    super.initState();
    _refreshRetrainStatus();
  }

  @override
  void dispose() {
    _fields.dispose();
    super.dispose();
  }

  Future<void> _refreshRetrainStatus() async {
    try {
      final status = await fetchRetrainStatus();
      if (!mounted) return;
      setState(() {
        _retrainStatus = status;
        _retrainStatusError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _retrainStatusError = e.toString());
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
      _result = null;
    });

    try {
      final result = await streamData(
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
        scalingEvent: _scalingEvent,
      );
      setState(() => _result = result);
      await _refreshRetrainStatus();
    } catch (e) {
      setState(() => _errorMessage = e.toString());
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Color _stateColor(BuildContext context, String state) {
    final scheme = Theme.of(context).colorScheme;
    switch (state) {
      case 'running':
        return scheme.primary;
      case 'completed':
        return Colors.green;
      case 'failed':
        return scheme.error;
      default:
        return scheme.outline;
    }
  }

  Widget _buildResultCard(BuildContext context) {
    final result = _result!;
    final justTriggeredRetrain = result.buffered == 0;
    return Card(
      color: Theme.of(context).colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(result.message, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (justTriggeredRetrain)
              const Text('Retraining started in the background.')
            else ...[
              LinearProgressIndicator(value: result.buffered / result.threshold),
              const SizedBox(height: 8),
              Text('Buffered ${result.buffered} / ${result.threshold}'),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildRetrainStatusCard(BuildContext context) {
    final status = _retrainStatus;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Retrain status', style: Theme.of(context).textTheme.titleMedium),
                ),
                IconButton(
                  icon: const Icon(Icons.refresh),
                  tooltip: 'Refresh',
                  onPressed: _refreshRetrainStatus,
                ),
              ],
            ),
            if (_retrainStatusError != null)
              Text(
                _retrainStatusError!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              )
            else if (status == null)
              const Text('Loading...')
            else ...[
              Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: _stateColor(context, status.state),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(status.state.toUpperCase()),
                ],
              ),
              const SizedBox(height: 8),
              Text('Rows in last retrain: ${status.rows}'),
              Text('n_estimators: ${status.nEstimators}'),
              if (status.trainAccuracy != null)
                Text('Train accuracy: ${(status.trainAccuracy! * 100).toStringAsFixed(1)}%'),
              if (status.startedAt != null) Text('Started: ${status.startedAt}'),
              if (status.completedAt != null) Text('Completed: ${status.completedAt}'),
              if (status.error != null)
                Text(
                  'Error: ${status.error}',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Stream Training Data')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ..._fields.build(setState),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Scaling event occurred'),
                subtitle: const Text('The ground-truth label to stream for retraining'),
                value: _scalingEvent,
                onChanged: (v) => setState(() => _scalingEvent = v),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _isSubmitting ? null : _submit,
                child: _isSubmitting
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Stream record'),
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
              if (_result != null) _buildResultCard(context),
              const SizedBox(height: 16),
              _buildRetrainStatusCard(context),
            ],
          ),
        ),
      ),
    );
  }
}
