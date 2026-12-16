import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pocket_pro/main.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('PocketPro dashboard loads', (tester) async {
    await tester.pumpWidget(const PocketProApp());
    await tester.pumpAndSettle();

    expect(find.text('PocketPro'), findsOneWidget);
    expect(find.text('Good to see you 👋'), findsOneWidget);
    expect(find.text('Monthly budget'), findsOneWidget);
  });
}
