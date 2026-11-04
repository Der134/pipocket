import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pipocket/ui/nav.dart';
import 'package:pipocket/ui/engine_page.dart';
import 'package:pipocket/ui/run_recovery.dart';
import 'run_recovery_test.dart' show RecoveryNoticeService;

void main() {
  for (final scale in [1.3, 1.5, 2.0]) {
    testWidgets('recovery dialogs fit at $scale', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final vm = EngineViewModel();
      await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(body: Builder(builder: (context) => Column(children: [
          TextButton(onPressed: () => confirmResetEngineAssets(context, vm), child: const Text('reset')),
          TextButton(onPressed: () => showRunRecovery(context, RecoveryNoticeService()), child: const Text('recover')),
        ]))),
      ));
      await tester.tap(find.text('reset'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('重置并安装').hitTestable(), findsOneWidget);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('recover'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('停止引擎').hitTestable(), findsOneWidget);
      await tester.tap(find.text('继续等待'));
      await tester.pumpAndSettle();
    });
    testWidgets('navigation labels fit at $scale', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: Scaffold(body: Row(children: [
            PiRail(index: 0, onSelect: (_) {}),
            Expanded(child: Align(
              alignment: Alignment.bottomCenter,
              child: PiBottomNav(index: 0, onSelect: (_) {}),
            )),
          ])),
        ),
      ));
      expect(tester.takeException(), isNull);
      for (final item in piNavItems) {
        expect(find.text(item.label), findsNWidgets(2));
      }
    });
  }
}
