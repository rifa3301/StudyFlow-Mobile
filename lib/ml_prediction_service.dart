import 'package:flutter_litert/flutter_litert.dart';

class MlPredictionService {
  Interpreter? _interpreter;

  Future<void> initialize() async {
    if (_interpreter != null) return;

    _interpreter = await Interpreter.fromAsset(
      'assets/models/task_completion_model.tflite',
    );
  }

  double predictTask({
    required Map<String, dynamic> task,
    required double completionRate,
  }) {
    final interpreter = _interpreter;

    if (interpreter == null) {
      throw StateError('ML model has not been initialized.');
    }

    const priorityMapping = {
      'low': 0,
      'medium': 1,
      'high': 2,
    };

    const subjectMapping = {
      'programming': 0,
      'mathematics': 1,
      'database systems': 2,
      'data structures': 3,
      'computer networks': 4,
      'other': 5,
    };

    final priority = priorityMapping[
          task['priority']?.toString().toLowerCase() ?? 'medium'
        ] ??
        1;

    final subject = subjectMapping[
          task['subject']?.toString().toLowerCase() ?? 'other'
        ] ??
        5;

    final dueDateValue = task['due_date'] ?? task['dueDate'];

    double daysRemaining = 0;

    if (dueDateValue != null) {
      final dueDate = DateTime.tryParse(dueDateValue.toString());

      if (dueDate != null) {
        daysRemaining =
            dueDate.difference(DateTime.now()).inMinutes / 1440.0;
      }
    }

    final normalizedDays =
        daysRemaining.clamp(-30.0, 30.0) / 30.0;

    final features = <double>[
      priority / 2.0,
      subject / 5.0,
      normalizedDays,
      completionRate.clamp(0.0, 1.0),
    ];

    final output = [[0.0]];

    interpreter.run([features], output);

    return output[0][0].clamp(0.0, 1.0);
  }

  void dispose() {
    _interpreter?.close();
    _interpreter = null;
  }
}
