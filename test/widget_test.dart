import 'package:flutter_test/flutter_test.dart';
import 'package:shuttle_speed/main.dart';

void main() {
  testWidgets('App launches and shows home screen', (WidgetTester tester) async {
    await tester.pumpWidget(const ShuttleSpeedApp());
    await tester.pumpAndSettle();

    // Verify the app title is displayed
    expect(find.text('SHUTTLE'), findsOneWidget);
    expect(find.text('SPEED'), findsOneWidget);
  });
}
