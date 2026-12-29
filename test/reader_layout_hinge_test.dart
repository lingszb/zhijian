import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wenku8_flutter/reader_book_layout.dart';

const _margin = 26.0;

ReaderBookLayout _resolve(
  Size viewport, {
  List<DisplayFeature> features = const [],
  Offset origin = Offset.zero,
}) => ReaderBookLayout.resolve(
  viewport: viewport,
  margin: _margin,
  features: features,
  origin: origin,
);

DisplayFeature _feature({
  required Rect bounds,
  required DisplayFeatureType type,
  DisplayFeatureState state = DisplayFeatureState.postureFlat,
}) => DisplayFeature(bounds: bounds, type: type, state: state);

void main() {
  const inner = Size(840, 900);
  const compact = Size(600, 960);

  group('DisplayFeature handling', () {
    test('no features keeps compact viewports as one full page', () {
      final layout = _resolve(compact);
      expect(layout.count, 1);
      expect(layout.pages.single, Offset.zero & compact);
      expect(layout.spine, isNull);
    });

    test('no features splits wide viewports around the synthetic gutter', () {
      final layout = _resolve(inner);
      expect(layout.count, 2);
      expect(layout.pages[0], const Rect.fromLTWH(0, 0, 394, 900));
      expect(layout.pages[1], const Rect.fromLTWH(446, 0, 394, 900));
      expect(layout.spine, const Rect.fromLTWH(408, 0, 24, 900));
    });

    test('vertical hinge keeps equal leaves clear of the physical crease', () {
      final layout = _resolve(
        inner,
        features: [
          _feature(
            bounds: const Rect.fromLTWH(416, 0, 8, 900),
            type: DisplayFeatureType.hinge,
          ),
        ],
      );
      expect(layout.count, 2);
      expect(layout.spine, isNull);
      expect(layout.pages[0], const Rect.fromLTWH(0, 0, 390, 900));
      expect(layout.pages[1], const Rect.fromLTWH(450, 0, 390, 900));
      // Both leaves keep the requested binding margin away from the hinge.
      expect(layout.pages[0].right, 416 - _margin);
      expect(layout.pages[1].left, 424 + _margin);
      expect(layout.pageSize, const Size(390, 900));
    });

    test('compact viewport with a vertical hinge shows one pane only', () {
      final layout = _resolve(
        compact,
        features: [
          _feature(
            bounds: const Rect.fromLTWH(296, 0, 8, 960),
            type: DisplayFeatureType.hinge,
          ),
        ],
      );
      expect(layout.count, 1);
      expect(layout.spine, isNull);
      expect(layout.pages.single, const Rect.fromLTRB(0, 0, 270, 960));
      expect(
        layout.pages.single.overlaps(const Rect.fromLTWH(296, 0, 8, 960)),
        isFalse,
      );
    });

    test('zero-width flat fold is ignored as a plain crease', () {
      final plain = _resolve(inner);
      final flat = _resolve(
        inner,
        features: [
          _feature(
            bounds: const Rect.fromLTWH(420, 0, 0, 900),
            type: DisplayFeatureType.fold,
            state: DisplayFeatureState.postureFlat,
          ),
        ],
      );
      expect(flat.count, 2);
      expect(flat.pages, plain.pages);
      expect(flat.spine, plain.spine);
      expect(flat.spine, isNotNull);
    });

    test('zero-width flat fold never narrows a compact inner screen', () {
      final flat = _resolve(
        compact,
        features: [
          _feature(
            bounds: const Rect.fromLTWH(300, 0, 0, 960),
            type: DisplayFeatureType.fold,
            state: DisplayFeatureState.postureFlat,
          ),
        ],
      );
      expect(flat.count, 1);
      expect(flat.pages.single, Offset.zero & compact);
      expect(flat.spine, isNull);
    });

    test('zero-height horizontal flat fold is ignored too', () {
      final plain = _resolve(compact);
      final flat = _resolve(
        compact,
        features: [
          _feature(
            bounds: const Rect.fromLTWH(0, 480, 600, 0),
            type: DisplayFeatureType.fold,
            state: DisplayFeatureState.postureFlat,
          ),
        ],
      );
      expect(flat.pages, plain.pages);
      expect(flat.spine, plain.spine);
    });

    test('zero-width fold in half-opened posture is a real vertical hinge', () {
      final flat = _resolve(
        inner,
        features: [
          _feature(
            bounds: const Rect.fromLTWH(420, 0, 0, 900),
            type: DisplayFeatureType.fold,
            state: DisplayFeatureState.postureFlat,
          ),
        ],
      );
      final halfOpened = _resolve(
        inner,
        features: [
          _feature(
            bounds: const Rect.fromLTWH(420, 0, 0, 900),
            type: DisplayFeatureType.fold,
            state: DisplayFeatureState.postureHalfOpened,
          ),
        ],
      );
      expect(flat.spine, isNotNull);
      expect(halfOpened.spine, isNull);
      expect(halfOpened.count, 2);
      expect(halfOpened.pages[0].right, 420 - _margin);
      expect(halfOpened.pages[1].left, 420 + _margin);
    });

    test(
      'half-opened vertical posture avoids the crease on a compact screen',
      () {
        final flat = _resolve(
          compact,
          features: [
            _feature(
              bounds: const Rect.fromLTWH(300, 0, 0, 960),
              type: DisplayFeatureType.fold,
              state: DisplayFeatureState.postureFlat,
            ),
          ],
        );
        final halfOpened = _resolve(
          compact,
          features: [
            _feature(
              bounds: const Rect.fromLTWH(300, 0, 0, 960),
              type: DisplayFeatureType.fold,
              state: DisplayFeatureState.postureHalfOpened,
            ),
          ],
        );
        expect(flat.pages.single, Offset.zero & compact);
        expect(halfOpened.count, 1);
        expect(halfOpened.spine, isNull);
        expect(halfOpened.pages.single, const Rect.fromLTRB(0, 0, 274, 960));
        expect(
          halfOpened.pages.single.right,
          lessThanOrEqualTo(300),
          reason: 'the page must not cross the half-opened crease',
        );
      },
    );

    test('occluding fold crease is treated as a hinge even when flat', () {
      final fold = _resolve(
        inner,
        features: [
          _feature(
            bounds: const Rect.fromLTWH(416, 0, 8, 900),
            type: DisplayFeatureType.fold,
            state: DisplayFeatureState.postureFlat,
          ),
        ],
      );
      final hinge = _resolve(
        inner,
        features: [
          _feature(
            bounds: const Rect.fromLTWH(416, 0, 8, 900),
            type: DisplayFeatureType.hinge,
            state: DisplayFeatureState.postureFlat,
          ),
        ],
      );
      expect(fold.pages, hinge.pages);
      expect(fold.count, 2);
      expect(fold.spine, isNull);
      expect(fold.pages[0], const Rect.fromLTWH(0, 0, 390, 900));
      expect(fold.pages[1], const Rect.fromLTWH(450, 0, 390, 900));
      expect(
        fold.pages[1].left - fold.pages[0].right,
        greaterThanOrEqualTo(8),
        reason: 'the occluding crease stays inside the binding gutter',
      );
    });

    test('horizontal half-opened fold keeps the larger unobstructed pane', () {
      final centered = _resolve(
        compact,
        features: [
          _feature(
            bounds: const Rect.fromLTWH(0, 480, 600, 0),
            type: DisplayFeatureType.fold,
            state: DisplayFeatureState.postureHalfOpened,
          ),
        ],
      );
      expect(centered.count, 1);
      expect(centered.spine, isNull);
      expect(centered.pages.single, const Rect.fromLTRB(0, 0, 600, 468));

      final lower = _resolve(
        compact,
        features: [
          _feature(
            bounds: const Rect.fromLTWH(0, 360, 600, 0),
            type: DisplayFeatureType.fold,
            state: DisplayFeatureState.postureHalfOpened,
          ),
        ],
      );
      expect(lower.count, 1);
      expect(lower.pages.single, const Rect.fromLTRB(0, 372, 600, 960));
    });

    test('feature bounds are shifted from window origin into layout space', () {
      final shifted = _resolve(
        inner,
        origin: const Offset(20, 40),
        features: [
          _feature(
            bounds: const Rect.fromLTWH(436, 40, 8, 900),
            type: DisplayFeatureType.hinge,
          ),
        ],
      );
      expect(shifted.count, 2);
      expect(shifted.spine, isNull);
      expect(shifted.pages[0].right, 416 - _margin);
      expect(shifted.pages[1].left, 424 + _margin);
    });
  });
}
