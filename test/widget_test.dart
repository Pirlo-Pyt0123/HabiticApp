import 'package:flutter_test/flutter_test.dart';

import 'package:cintapp/main.dart';

void main() {
  testWidgets('App builds and shows home screen', (WidgetTester tester) async {
    await tester.pumpWidget(const HapticNavApp());

    expect(find.text('HápticNav'), findsOneWidget);
  });
}
