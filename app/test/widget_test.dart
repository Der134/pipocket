import 'package:flutter_test/flutter_test.dart';
import 'package:pipocket/main.dart';

void main() {
  testWidgets('app boots to shell', (tester) async {
    await tester.pumpWidget(const PiPocketApp());
    expect(find.text('连接电脑'), findsOneWidget);
  });
}
