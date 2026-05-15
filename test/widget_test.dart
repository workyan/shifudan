import 'package:flutter_test/flutter_test.dart';

import 'package:shifudan/main.dart';

void main() {
  testWidgets('renders Shifudan dashboard shell', (tester) async {
    await tester.pumpWidget(
      ShifudanApp(controllerFuture: AppController.seededForTest()),
    );
    await tester.pumpAndSettle();

    expect(find.text('师傅单'), findsWidgets);
    expect(find.text('本地优先'), findsOneWidget);
    expect(find.text('工单'), findsOneWidget);
    expect(find.text('客户'), findsOneWidget);
    expect(find.text('报价'), findsOneWidget);
  });
}
