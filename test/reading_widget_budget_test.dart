import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _pluginPath =
    'android/app/src/main/kotlin/org/mewx/wenku8_flutter/ReadingWidgetsPlugin.kt';
const _cardsPath =
    'android/app/src/main/kotlin/org/mewx/wenku8_flutter/ReadingWidgetCards.kt';
const _manifestPath = 'android/app/src/main/AndroidManifest.xml';

String _kotlinBlock(String source, String startMarker) {
  final start = source.indexOf(startMarker);
  expect(start, isNonNegative, reason: 'missing $startMarker');
  final open = source.indexOf('{', start);
  expect(open, isNonNegative, reason: 'missing body for $startMarker');
  var depth = 0;
  for (var i = open; i < source.length; i++) {
    final ch = source[i];
    if (ch == '{') depth++;
    if (ch == '}') {
      depth--;
      if (depth == 0) return source.substring(start, i + 1);
    }
  }
  fail('unbalanced block for $startMarker');
}

int _intConstant(String source, String name) {
  final match = RegExp(
    'const val $name\\s*=\\s*([0-9_]+)L?',
  ).firstMatch(source);
  expect(match, isNotNull, reason: 'missing constant $name');
  return int.parse(match!.group(1)!.replaceAll('_', ''));
}

int _sampleFor(int width, int height, int maxEdge, int maxPixels) {
  var sample = 1;
  while (width ~/ sample > maxEdge ||
      height ~/ sample > maxEdge ||
      (width ~/ sample) * (height ~/ sample) > maxPixels) {
    sample *= 2;
  }
  return sample;
}

void main() {
  test('refreshAll isolates per-instance failures and continues', () {
    final plugin = File(_pluginPath).readAsStringSync();
    final refreshAll = _kotlinBlock(plugin, 'fun refreshAll(context: Context)');
    final updateSafely = _kotlinBlock(plugin, 'private fun updateSafely(');
    final onUpdate = _kotlinBlock(
      plugin,
      'override fun onUpdate(context: Context',
    );
    final onOptionsChanged = _kotlinBlock(
      plugin,
      'override fun onAppWidgetOptionsChanged(',
    );

    // Each instance is refreshed through the guarded wrapper, never directly.
    expect(refreshAll, contains('updateSafely(context, manager, it, family)'));
    expect(refreshAll, isNot(contains('update(context, manager, it, family)')));
    expect(
      refreshAll,
      contains('manager.getAppWidgetIds(ComponentName(context, type))'),
    );
    expect(onUpdate, contains('updateSafely(context, manager, id, family)'));
    expect(onUpdate, isNot(contains('update(context, manager, id, family)')));
    expect(
      onOptionsChanged,
      contains('updateSafely(context, manager, id, family)'),
    );
    expect(
      onOptionsChanged,
      isNot(contains('update(context, manager, id, family)')),
    );

    // The wrapper catches the instance error, records it and swallows it.
    expect(
      updateSafely,
      contains('runCatching { update(context, manager, id, family) }'),
    );
    expect(updateSafely, contains('.onFailure'));
    expect(updateSafely, contains('Log.w(widgetLogTag'));
    expect(plugin, contains('import android.util.Log'));
  });

  test('desktop images are bounded and sampled before RemoteViews', () {
    final plugin = File(_pluginPath).readAsStringSync();
    final update = _kotlinBlock(
      plugin,
      'private fun update(context: Context, manager: AppWidgetManager, id: Int, family: Int)',
    );
    final decode = _kotlinBlock(plugin, 'internal fun decodeDesktopImage(');

    expect(_intConstant(plugin, 'widgetImageMaxBytes'), 2 * 1024 * 1024);
    expect(_intConstant(plugin, 'widgetBitmapMaxBytes'), 2 * 1024 * 1024);
    expect(_intConstant(plugin, 'widgetBitmapMaxEdge'), 1024);
    expect(
      plugin,
      contains('widgetBitmapMaxPixels = widgetBitmapMaxBytes / 4'),
    );

    // Design path uses the bounded decoder; no raw full-size decode remains.
    expect(update, contains('decodeDesktopImage(context, imagePath)'));
    expect(update, isNot(contains('BitmapFactory.decodeFile(it)')));
    expect(
      update,
      contains('if (image == null) ReadingWidgetDesignViews.create('),
    );
    expect(
      update,
      contains('setImageViewBitmap(R.id.widget_rendered_face, image)'),
    );

    // File validation, bounds decode, sampling and post-decode rejection.
    expect(
      decode,
      contains('file.parentFile != File(context.filesDir, "reading-desktop")'),
    );
    expect(decode, contains('file.length() !in 8L..widgetImageMaxBytes'));
    expect(decode, contains('inJustDecodeBounds = true'));
    expect(decode, contains('width / sample > widgetBitmapMaxEdge'));
    expect(decode, contains('height / sample > widgetBitmapMaxEdge'));
    expect(decode, contains('> widgetBitmapMaxPixels'));
    expect(decode, contains('inSampleSize = sample'));
    expect(decode, contains('bitmap.width > widgetBitmapMaxEdge'));
    expect(decode, contains('bitmap.height > widgetBitmapMaxEdge'));
    expect(
      decode,
      contains('bitmap.byteCount.toLong() > widgetBitmapMaxBytes'),
    );
    expect(decode, contains('bitmap.recycle()'));
    expect(decode, contains('return@runCatching null'));

    // Existing cover decode stays capped as before.
    final cover = _kotlinBlock(plugin, 'internal fun decodeCover(');
    expect(
      cover,
      contains(
        'while (bounds.outWidth / sample > 360 || bounds.outHeight / sample > 540) sample *= 2',
      ),
    );
  });

  test('bitmap budget keeps generated renders and samples oversized ones', () {
    final plugin = File(_pluginPath).readAsStringSync();
    final maxBytes = _intConstant(plugin, 'widgetBitmapMaxBytes');
    final maxEdge = _intConstant(plugin, 'widgetBitmapMaxEdge');
    final maxPixels = maxBytes ~/ 4;

    // Largest bundled desktop render (600x600 at scale 2) stays unsampled.
    expect(_sampleFor(600, 600, maxEdge, maxPixels), 1);
    expect(600 * 600 * 4, lessThanOrEqualTo(maxBytes));

    // Oversized inputs are sampled until both edge and byte caps fit.
    for (final (width, height) in [(1024, 1024), (3000, 3000), (4096, 512)]) {
      final sample = _sampleFor(width, height, maxEdge, maxPixels);
      expect(sample, greaterThan(1));
      final sampledWidth = width ~/ sample;
      final sampledHeight = height ~/ sample;
      expect(sampledWidth, lessThanOrEqualTo(maxEdge));
      expect(sampledHeight, lessThanOrEqualTo(maxEdge));
      expect(sampledWidth * sampledHeight * 4, lessThanOrEqualTo(maxBytes));
    }
  });

  test('existing file limits, dual icons and legacy receivers stay intact', () {
    final plugin = File(_pluginPath).readAsStringSync();
    final cards = File(_cardsPath).readAsStringSync();
    final manifest = File(_manifestPath).readAsStringSync();

    // 8 B–2 MiB validation remains on both publish paths.
    expect(plugin, contains('source.length() in 8..2_097_152'));
    expect(cards, contains('source.length() in 8..2_097_152'));

    // Bound cards keep their guarded render and light/dark Icon payloads.
    final render = _kotlinBlock(
      cards,
      'fun render(c: Context, manager: AppWidgetManager, id: Int, family: Int)',
    );
    expect(render, contains('return runCatching {'));
    expect(render, contains('}.getOrNull()'));
    expect(render, contains('Icon.createWithData(bytes, 0, bytes.size)'));
    expect(
      render,
      contains(
        'views.setIcon(R.id.widget_rendered_face, "setImageIcon", icon("light"), icon("dark"))',
      ),
    );
    expect(
      render,
      contains(
        'views.setImageViewIcon(R.id.widget_rendered_face, icon(if (dark) "dark" else "light"))',
      ),
    );

    // Legacy theme ids and snapshot preference key remain readable.
    expect(plugin, contains('"cream", "paper" ->'));
    expect(plugin, contains('"night" ->'));
    expect(plugin, contains('reading_widgets_v1'));

    // Old widget receiver names and quote-next action are unchanged.
    expect(manifest, contains('android:name=".ReadingSmallWidget"'));
    expect(manifest, contains('android:name=".ReadingMediumWidget"'));
    expect(manifest, contains('android:name=".ReadingLargeWidget"'));
    expect(plugin, contains('context.packageName + ".WIDGET_QUOTE_NEXT"'));
    expect(cards, contains('binding_\$id'));
    expect(cards, contains('quote_\$id'));
  });
}
