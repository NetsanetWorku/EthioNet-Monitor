import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/main.dart';

void main() {
  testWidgets('EthioNet Monitor launches successfully', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const EthioNetMonitor());

    // Verify the app launches.
    expect(find.byType(EthioNetMonitor), findsOneWidget);

    // Verify the splash screen appears.
    expect(find.byType(SplashScreen), findsOneWidget);

    // Allow the splash timer to finish.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // Verify navigation to the home screen.
    expect(find.byType(HomeScreen), findsOneWidget);
  });
}
