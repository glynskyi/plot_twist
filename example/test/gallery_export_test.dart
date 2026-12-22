import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:plot_twist/plot_twist.dart';
import 'package:plot_twist_example/demos/a30_json_chart.dart';
import 'package:plot_twist_example/main.dart';
import 'package:plot_twist_example/shared/copy_code.dart';
import 'package:plot_twist_example/shared/ui.dart';

void main() {
  String? clipboard;
  setUp(() {
    clipboard = null;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboard = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
  });

  testWidgets('A34 opens from the gallery and pins the closest sample across three series', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1100, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const GalleryApp());
    await tester.pumpAndSettle();
    expect(find.text('758'), findsOneWidget);
    expect(find.text('pub.dev'), findsOneWidget);
    final chart = tester.getRect(find.byType(Chart));
    Offset point(double x, double y) =>
        chart.topLeft + Offset(chart.width * x / 16, chart.height * (1 - y / 1000));
    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(point(9, 410)));
    await tester.pump();
    expect(find.text('iOS\n09:00'), findsOneWidget);
    expect(find.text('413'), findsOneWidget);
    await tester.tapAt(point(9, 185));
    await tester.pump();
    expect(find.text('Android\n09:00'), findsOneWidget);
    expect(find.text('181'), findsOneWidget);
    await tester.sendEventToBinding(mouse.hover(point(9, 750)));
    await tester.pump();
    expect(find.text('181'), findsOneWidget);
    await tester.tapAt(point(9, 185));
    await tester.pump();
    expect(find.text('181'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A34 fits a phone and its source runs without gallery imports', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 740));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final demo = demos[demoIndexOf('/a34')!];
    await tester.pumpWidget(MaterialApp(home: DemoPage(demo: demo)));
    await tester.pumpAndSettle();
    expect(find.text('758'), findsOneWidget);
    await tester.tap(find.text('Source'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copy install command'));
    await tester.pump();
    expect(clipboard, 'flutter pub add plot_twist');
    await tester.tap(find.text('Copy main.dart'));
    await tester.pump();
    expect(clipboard, File('lib/demos/${demo.file}').readAsStringSync());
    expect(clipboard, contains('void main()'));
    expect(clipboard, isNot(contains('material_ui')));
    expect(clipboard, isNot(contains('../shared')));
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  testWidgets('A30 exports the edited JSON as data and disables copying for invalid input', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1120, 760));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: JsonChartDemo())));
    await tester.pumpAndSettle();
    final input = const JsonEncoder.withIndent('  ').convert({
      'title': r'''Sales "Q1" \ € ${campaign} for $5''',
      'series': [
        {
          'type': 'bar',
          'data': [2, 5, 8],
        },
      ],
    });
    await tester.enterText(find.byType(TextField), input);
    await tester.pump();
    await tester.tap(find.text('Copy main.dart'));
    await tester.pump();
    final code = clipboard!;
    expect(code, contains('void main()'));
    expect(code, contains('JsonChart(source)'));
    expect(code, isNot(contains('material_ui')));
    expect(code, contains(r'\${campaign} for \$5'));
    final chunks = code.split('const source =\n').last.split(';\n\nvoid main()').first.split('\n');
    final original = chunks.map((part) => jsonDecode(part.trim().replaceAll(r'\$', r'$'))).join();
    expect(original, input);
    await tester.enterText(find.byType(TextField), '{"series": [');
    await tester.pump();
    expect(tester.widget<CopyCode>(find.byType(CopyCode)).code, isNull);
    expect(find.byType(BarSeries), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
