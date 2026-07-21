import 'package:flutter_test/flutter_test.dart';

import 'package:resolva/main.dart';

void main() {
  testWidgets('shows the login screen', (WidgetTester tester) async {
    await tester.pumpWidget(const ResolvaApp());
    await tester.pumpAndSettle();

    expect(find.text('Resolva'), findsAtLeastNWidgets(1));
    expect(find.text('URL API'), findsNothing);
    expect(find.text('Email'), findsOneWidget);
  });
}
