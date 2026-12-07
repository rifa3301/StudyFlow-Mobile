import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studyflow_flutter/main.dart';

void main() {
  testWidgets('StudyFlow welcome page displays correctly', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: WelcomePage(),
      ),
    );

    expect(find.text('StudyFlow'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);
    expect(find.text('Log In'), findsOneWidget);
    expect(
      find.text('A better way to find your flow.'),
      findsOneWidget,
    );
  });
}
