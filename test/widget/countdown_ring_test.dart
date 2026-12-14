import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tessera_authenticator/presentation/shared/widgets/countdown_ring.dart';

const Color _progress = Color(0xFF2DD4BF);
const Color _track = Color(0xFF23384A);

Future<void> _pumpRing(
  WidgetTester tester, {
  double fraction = 0.5,
  int seconds = 17,
  double size = 44,
  String semanticsLabel = 'Code expires in 17 seconds',
}) {
  return tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(useMaterial3: true),
      home: Scaffold(
        body: Center(
          child: CountdownRing(
            fraction: fraction,
            seconds: seconds,
            color: _progress,
            trackColor: _track,
            semanticsLabel: semanticsLabel,
            size: size,
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('CountdownRing', () {
    testWidgets('paints at fraction 0, 0.5, and 1 without throwing', (
      tester,
    ) async {
      for (final double fraction in <double>[0, 0.5, 1]) {
        await _pumpRing(tester, fraction: fraction);
        await tester.pump();

        expect(tester.takeException(), isNull, reason: 'fraction $fraction');
        expect(find.byType(CountdownRing), findsOneWidget);
        expect(find.text('17'), findsOneWidget);
      }
    });

    testWidgets('keeps a fixed size and wraps itself in RepaintBoundary', (
      tester,
    ) async {
      await _pumpRing(tester);
      expect(tester.getSize(find.byType(CountdownRing)), const Size(44, 44));
      expect(
        find.descendant(
          of: find.byType(CountdownRing),
          matching: find.byType(RepaintBoundary),
        ),
        findsWidgets,
      );

      await _pumpRing(tester, size: 72);
      expect(tester.getSize(find.byType(CountdownRing)), const Size(72, 72));
      expect(tester.takeException(), isNull);
    });

    testWidgets('exposes the injected semantics label', (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      try {
        await _pumpRing(tester, semanticsLabel: 'Ring closing in seventeen');

        expect(
          find.bySemanticsLabel('Ring closing in seventeen'),
          findsOneWidget,
        );
      } finally {
        handle.dispose();
      }
    });
  });

  group('CountdownRingPainter', () {
    test('shouldRepaint compares every paint field', () {
      const CountdownRingPainter painter = CountdownRingPainter(
        fraction: 0.5,
        color: _progress,
        trackColor: _track,
        strokeWidth: 4,
      );

      expect(
        painter.shouldRepaint(
          const CountdownRingPainter(
            fraction: 0.5,
            color: _progress,
            trackColor: _track,
            strokeWidth: 4,
          ),
        ),
        isFalse,
      );
      expect(
        painter.shouldRepaint(
          const CountdownRingPainter(
            fraction: 0.6,
            color: _progress,
            trackColor: _track,
            strokeWidth: 4,
          ),
        ),
        isTrue,
      );
      expect(
        painter.shouldRepaint(
          const CountdownRingPainter(
            fraction: 0.5,
            color: _track,
            trackColor: _track,
            strokeWidth: 4,
          ),
        ),
        isTrue,
      );
      expect(
        painter.shouldRepaint(
          const CountdownRingPainter(
            fraction: 0.5,
            color: _progress,
            trackColor: _progress,
            strokeWidth: 4,
          ),
        ),
        isTrue,
      );
      expect(
        painter.shouldRepaint(
          const CountdownRingPainter(
            fraction: 0.5,
            color: _progress,
            trackColor: _track,
            strokeWidth: 6,
          ),
        ),
        isTrue,
      );
    });

    test('clamps out-of-range and non-finite fractions while painting', () {
      for (final double fraction in <double>[-0.5, 1.5, double.nan]) {
        final ui.PictureRecorder recorder = ui.PictureRecorder();
        final ui.Canvas canvas = ui.Canvas(recorder);
        CountdownRingPainter(
          fraction: fraction,
          color: _progress,
          trackColor: _track,
          strokeWidth: 4,
        ).paint(canvas, const Size(44, 44));
        recorder.endRecording().dispose();
      }
    });
  });
}
