import 'package:flutter_test/flutter_test.dart';

import 'package:qualite_agence/main.dart';

void main() {
  testWidgets('shows the login screen', (WidgetTester tester) async {
    await tester.pumpWidget(const QualiteAgenceApp());
    await tester.pumpAndSettle();

    expect(find.text('FINCA'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('URL API'), findsOneWidget);
  });
}
