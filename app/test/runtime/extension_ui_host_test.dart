import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pipocket/engine_service.dart';
import 'package:pipocket/extension_ui_host.dart';

class _DialogObserver extends NavigatorObserver {
  final dialogs = <RawDialogRoute<dynamic>>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is RawDialogRoute<dynamic>) dialogs.add(route);
  }
}

void main() {
  testWidgets('input controller stays alive during dialog exit', (tester) async {
    addTearDown(() => EngineService.instance.extUi.cancelAll());
    final observer = _DialogObserver();
    await tester.pumpWidget(MaterialApp(
      navigatorKey: rootNavigatorKey,
      navigatorObservers: [observer],
      builder: (context, child) => ExtensionUiHost(child: child!),
      home: const Scaffold(),
    ));

    EngineService.instance.extUi.handle({
      'type': 'extension_ui_request',
      'id': 'r12-input',
      'method': 'input',
      'title': 'R12 input',
    });
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('R12 input'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'typed-r12');
    final popped = observer.dialogs.single.popped;
    await tester.tap(find.text('发送'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byType(TextField), findsOneWidget);
    final exitError = tester.takeException();
    expect(await popped, 'typed-r12');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(exitError, isNull);
  });

  testWidgets('input cancel keeps controller alive during dialog exit and pops null', (tester) async {
    addTearDown(() => EngineService.instance.extUi.cancelAll());
    final observer = _DialogObserver();
    await tester.pumpWidget(MaterialApp(
      navigatorKey: rootNavigatorKey,
      navigatorObservers: [observer],
      builder: (context, child) => ExtensionUiHost(child: child!),
      home: const Scaffold(),
    ));

    EngineService.instance.extUi.handle({
      'type': 'extension_ui_request',
      'id': 'r12-cancel',
      'method': 'input',
      'title': 'R12 cancel',
    });
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('R12 cancel'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'typed-then-cancel');
    final popped = observer.dialogs.single.popped;
    await tester.tap(find.text('取消'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    // 退场动画期间 controller 与弹窗路由同寿命：TextField 仍在树上，无 disposed 异常。
    expect(find.byType(TextField), findsOneWidget);
    final exitError = tester.takeException();
    expect(await popped, isNull); // 取消语义：路由结果为 null
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(exitError, isNull);
  });
}
