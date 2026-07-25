import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_app/main.dart';

void main() {
  testWidgets('Prediction form renders with all fields', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('Kubernetes Scaling Predictor'), findsWidgets);
    expect(find.widgetWithText(FilledButton, 'Predict'), findsOneWidget);
    expect(find.byType(DropdownButtonFormField<String>), findsNWidgets(3));
  });
}
