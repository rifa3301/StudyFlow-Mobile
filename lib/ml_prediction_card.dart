import 'package:flutter/material.dart';

import 'core/theme/app_colors.dart';
import 'ml_prediction_service.dart';

class MlPredictionCard extends StatefulWidget {
  final List<Map<String, dynamic>> tasks;
  final double completionRate;

  const MlPredictionCard({
    super.key,
    required this.tasks,
    required this.completionRate,
  });

  @override
  State<MlPredictionCard> createState() => _MlPredictionCardState();
}

class _MlPredictionCardState extends State<MlPredictionCard> {
  final MlPredictionService _predictionService = MlPredictionService();

  bool _isLoading = true;
  String? _error;
  String? _selectedTaskId;
  double? _prediction;

  List<Map<String, dynamic>> get _pendingTasks {
    return widget.tasks.where((task) {
      final status = task['status']?.toString().toLowerCase();
      return status != 'completed' && status != 'complete';
    }).toList();
  }

  @override
  void initState() {
    super.initState();
    _initializeModel();
  }

  Future<void> _initializeModel() async {
    try {
      await _predictionService.initialize();

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _selectInitialTask();
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _error = 'Could not load the prediction model.';
      });
    }
  }

  void _selectInitialTask() {
    final tasks = _pendingTasks;

    if (tasks.isEmpty) return;

    final id = tasks.first['task_id']?.toString();

    if (id != null) {
      setState(() {
        _selectedTaskId = id;
      });
      _runPrediction();
    }
  }

  void _runPrediction() {
    final tasks = _pendingTasks;

    final selectedTasks = tasks.where(
      (task) => task['task_id']?.toString() == _selectedTaskId,
    );

    if (selectedTasks.isEmpty) {
      setState(() {
        _prediction = null;
      });
      return;
    }

    try {
      final result = _predictionService.predictTask(
        task: selectedTasks.first,
        completionRate: widget.completionRate,
      );

      setState(() {
        _prediction = result;
        _error = null;
      });
    } catch (e) {
      setState(() {
        _error = 'Prediction could not be generated.';
        _prediction = null;
      });
    }
  }

  @override
  void didUpdateWidget(covariant MlPredictionCard oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (!_isLoading &&
        (oldWidget.completionRate != widget.completionRate ||
            oldWidget.tasks != widget.tasks)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;

        if (!_pendingTasks.any(
          (task) => task['task_id']?.toString() == _selectedTaskId,
        )) {
          _selectedTaskId = _pendingTasks.isEmpty
              ? null
              : _pendingTasks.first['task_id']?.toString();
        }

        if (_selectedTaskId != null) {
          _runPrediction();
        } else {
          setState(() {
            _prediction = null;
          });
        }
      });
    }
  }

  @override
  void dispose() {
    _predictionService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tasks = _pendingTasks;

    return Card(
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.auto_graph,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Task Completion Prediction',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'On-device ML estimates the likelihood of completing a task on time.',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 18),

            if (_isLoading)
              const Center(child: CircularProgressIndicator())
            else if (_error != null)
              Text(
                _error!,
                style: const TextStyle(color: Colors.red),
              )
            else if (tasks.isEmpty)
              Text(
                'No pending tasks available for prediction.',
                style: TextStyle(color: AppColors.textSecondary),
              )
            else ...[
              DropdownButtonFormField<String>(
                initialValue: _selectedTaskId,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Select a pending task',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                items: tasks
                    .map((task) {
                      final id = task['task_id']?.toString();

                      if (id == null) return null;

                      return DropdownMenuItem<String>(
                        value: id,
                        child: Text(
                          task['title']?.toString() ?? 'Untitled task',
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    })
                    .whereType<DropdownMenuItem<String>>()
                    .toList(),
                onChanged: (value) {
                  setState(() {
                    _selectedTaskId = value;
                    _prediction = null;
                  });
                  _runPrediction();
                },
              ),
              const SizedBox(height: 20),
              if (_prediction != null) ...[
                Center(
                  child: Text(
                    '${(_prediction! * 100).toStringAsFixed(1)}%',
                    style: TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Center(
                  child: Text(
                    'Estimated on-time completion likelihood',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ],
            const SizedBox(height: 14),
            Text(
              'Prediction runs locally on this device. The model was trained using synthetic sample data.',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
