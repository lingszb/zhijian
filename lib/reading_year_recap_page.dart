import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import 'app_interactions.dart';
import 'app_ui.dart';
import 'book_identity.dart';
import 'catalog.dart';
import 'feature_pages.dart';
import 'library_state.dart';
import 'offline_repository.dart';
import 'pages.dart' show ReaderLoaderPage;
import 'reading_statistics_data.dart';
import 'reading_year_recap.dart';

class ReadingYearRecapPage extends StatefulWidget {
  const ReadingYearRecapPage({
    super.key,
    required this.state,
    required this.repository,
    this.now,
    this.year,
  });

  final LibraryState state;
  final NovelRepository repository;
  final DateTime? now;
  final int? year;

  @override
  State<ReadingYearRecapPage> createState() => _ReadingYearRecapPageState();
}

class _ReadingYearRecapPageState extends State<ReadingYearRecapPage> {
  late int _year = widget.year ?? _now.year;

  DateTime get _now => widget.now ?? DateTime.now();

  ReadingYearRecap get _recap => ReadingYearRecap(
    state: widget.state,
    repository: widget.repository,
    now: _now,
    year: _year,
  );

  bool get _reduceMotion =>
      widget.state.reduceMotion || MediaQuery.disableAnimationsOf(context);

  Novel? _currentBook(int id) {
    final repository = widget.repository;
    if (repository is OfflineNovelRepository && isLocalBook(id)) {
      // The imported original is authoritative for local books: a deleted
      // import must not reopen from a stale recap snapshot or cached metadata.
      return repository.local?.book(id);
    }
    return recapBook(widget.state, repository, id);
  }

  Future<void> _openBook(StatisticsBookDays entry) async {
    final book = _currentBook(entry.id);
    if (book == null) {
      showNovelFeedback(context, '这本书已不在当前书库，无法打开');
      return;
    }
    await widget.state.rememberNovel(book);
    if (!mounted) return;
    await pushNovelPage<void>(
      context,
      ReaderLoaderPage(
        novel: book,
        state: widget.state,
        repository: widget.repository,
      ),
      reduceMotion: widget.state.reduceMotion,
    );
  }

  @override
  Widget build(BuildContext context) {
    final recap = _recap;
    final years = recapYears(widget.state, _now);
    final colors = Theme.of(context).colorScheme;
    return ArchiveFeaturePage(
      title: '${recap.year} 阅读回顾',
      code: 'READING / YEAR',
      child: ListView(
        padding: featurePadding(context),
        children: [
          Text(
            recap.hasRecordedDays ? '以下内容来自本年已记录的阅读，不含推测补全。' : '本年还没有可展示的阅读记录。',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (years.length > 1) ...[
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final year in years)
                  ChoiceChip(
                    key: ValueKey('year-recap-year-$year'),
                    label: Text('$year'),
                    selected: year == _year,
                    onSelected: (_) {
                      if (year == _year) return;
                      setState(() => _year = year);
                    },
                  ),
              ],
            ),
          ],
          if (recap.books.isNotEmpty) ...[
            const SizedBox(height: 24),
            const ArchiveSection(title: '本年书页', code: 'COVERS'),
            const SizedBox(height: 12),
            _YearCoverDeck(
              key: ValueKey('year-recap-deck-$_year'),
              books: recap.books,
              reduceMotion: _reduceMotion,
              onOpen: _openBook,
            ),
          ],
          if (recap.featured case final featured?) ...[
            const SizedBox(height: 16),
            GlassTextButton(
              key: const ValueKey('year-recap-revisit'),
              onPressed: () => _openBook(featured),
              child: AppText('继续阅读《${featured.title}》'),
            ),
          ],
          const SizedBox(height: 28),
          const ArchiveSection(title: '本年记录', code: 'YEAR / FACTS'),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = 10.0;
              final minimumWidth = MediaQuery.textScalerOf(context).scale(148);
              final columns =
                  ((constraints.maxWidth + gap) / (minimumWidth + gap))
                      .floor()
                      .clamp(1, 5);
              final width =
                  (constraints.maxWidth - (columns - 1) * gap) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: 10,
                children: [
                  _Fact(label: '阅读时长', value: _duration(recap.recordedSeconds)),
                  _Fact(label: '活跃天数', value: '${recap.activeDays} 天'),
                  _Fact(label: '阅读书目', value: '${recap.bookCount} 本'),
                  _Fact(
                    label: '阅读页数',
                    value: recap.data.analysis.pagesRead == null
                        ? '未记录'
                        : '${recap.data.analysis.pagesRead} 页',
                  ),
                  _Fact(
                    label: '阅读字数',
                    value: recap.data.analysis.wordsRead == null
                        ? '未记录'
                        : '${recap.data.analysis.wordsRead} 字',
                  ),
                ].map((fact) => SizedBox(width: width, child: fact)).toList(),
              );
            },
          ),
          if (!recap.hasRecordedDays)
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: Text(
                '打开一本书并停留阅读后，这里会按真实记录汇总。',
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
            ),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value});
  final String label, value;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: 6),
          Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _YearCoverDeck extends StatefulWidget {
  const _YearCoverDeck({
    super.key,
    required this.books,
    required this.reduceMotion,
    required this.onOpen,
  });

  final List<StatisticsBookDays> books;
  final bool reduceMotion;
  final Future<void> Function(StatisticsBookDays book) onOpen;

  @override
  State<_YearCoverDeck> createState() => _YearCoverDeckState();
}

class _YearCoverDeckState extends State<_YearCoverDeck>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion =
      AnimationController.unbounded(vsync: this)
        ..addListener(_syncPage)
        ..addStatusListener(_settlePage);
  double _page = 0;
  double _swipe = 0;
  double _stride = 168;
  int _anchor = 0;
  double _dragStart = 0;
  bool _pointerCancelled = false;

  int get _last => widget.books.length - 1;
  int get _index => _page.round().clamp(0, _last);
  StatisticsBookDays get _current => widget.books[_index];

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  void _go(int next) {
    final target = next.clamp(0, _last).toDouble();
    if (target == _page && !_motion.isAnimating) return;
    _anchor = target.round();
    if (widget.reduceMotion) {
      _motion.stop();
      setState(() {
        _page = target;
        _swipe = 0;
      });
      return;
    }
    _springTo(target);
  }

  void _springTo(double target, {double velocity = 0}) {
    _motion
      ..stop()
      ..value = _page
      ..animateWith(
        SpringSimulation(NovelMotion.spring, _page, target, velocity),
      );
  }

  void _onDragStart(DragStartDetails details) {
    _anchor = _index;
    _dragStart = _page;
    _pointerCancelled = false;
    _swipe = 0;
    _motion.stop();
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (widget.reduceMotion) {
      _swipe += details.delta.dx;
      return;
    }
    _motion.stop();
    setState(() {
      _page = (_page - details.delta.dx / _stride).clamp(0, _last.toDouble());
    });
  }

  void _onDragEnd(DragEndDetails details) {
    final velocity = details.velocity.pixelsPerSecond.dx;
    // A pointer cancel is reported as a drag end before the cancel reaches the
    // pointer listener, so settle once the whole event has been dispatched.
    scheduleMicrotask(() {
      if (!mounted) return;
      if (_pointerCancelled) {
        _onDragCancel();
        return;
      }
      _settleDrag(velocity);
    });
  }

  void _settleDrag(double velocity) {
    if (widget.reduceMotion) {
      var next = _anchor;
      if (_swipe < -56 || velocity < -420) next++;
      if (_swipe > 56 || velocity > 420) next--;
      _go(next);
      return;
    }
    final pageVelocity = -velocity / _stride;
    var target = _page.round();
    if (pageVelocity > 0.65) {
      target = _page.floor() + 1;
    } else if (pageVelocity < -0.65) {
      target = _page.ceil() - 1;
    } else {
      final travel = _page - _dragStart;
      target = _anchor;
      if (travel > 0.22) target = math.max(_anchor + 1, _page.round());
      if (travel < -0.22) target = math.min(_anchor - 1, _page.round());
    }
    target = target.clamp(0, _last);
    _anchor = target;
    _springTo(target.toDouble(), velocity: pageVelocity);
  }

  void _onDragCancel() {
    _swipe = 0;
    _pointerCancelled = false;
    if (widget.reduceMotion) return;
    _springTo(_anchor.toDouble());
  }

  void _syncPage() {
    if (mounted && _motion.isAnimating) {
      setState(() => _page = _motion.value);
    }
  }

  void _settlePage(AnimationStatus status) {
    if (!mounted || status != AnimationStatus.completed) return;
    final settled = _anchor.clamp(0, _last).toDouble();
    if (_page != settled) setState(() => _page = settled);
  }

  @override
  Widget build(BuildContext context) {
    final book = _current.book;
    return Column(
      children: [
        Semantics(
          label:
              '本年读过的书，第 ${_index + 1} 本，共 ${widget.books.length} 本，${_current.title}',
          child: Focus(
            onKeyEvent: (node, event) {
              if (event is! KeyDownEvent) return KeyEventResult.ignored;
              if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
                _go(_index + 1);
                return KeyEventResult.handled;
              }
              if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
                _go(_index - 1);
                return KeyEventResult.handled;
              }
              return KeyEventResult.ignored;
            },
            child: GestureDetector(
              key: const ValueKey('year-recap-deck'),
              onHorizontalDragStart: _onDragStart,
              onHorizontalDragUpdate: _onDragUpdate,
              onHorizontalDragEnd: _onDragEnd,
              onHorizontalDragCancel: _onDragCancel,
              onTap: () => widget.onOpen(_current),
              child: Listener(
                onPointerCancel: (_) => _pointerCancelled = true,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    _stride = math.max(148, constraints.maxWidth * 0.42);
                    final page = widget.reduceMotion
                        ? _index.toDouble()
                        : _page;
                    final order =
                        [
                          for (var i = 0; i < widget.books.length; i++)
                            if ((i - page).abs() <= 1.6) i,
                        ]..sort(
                          (a, b) =>
                              (b - page).abs().compareTo((a - page).abs()),
                        );
                    return SizedBox(
                      height: 248,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          for (final i in order)
                            _coverCard(
                              widget.books[i],
                              offset: (i - page) * _stride,
                              scale: 1 - 0.1 * (i - page).abs().clamp(0, 1),
                              opacity: 1 - 0.45 * (i - page).abs().clamp(0, 1),
                              turns: widget.reduceMotion
                                  ? 0
                                  : ((page - i) * 0.05).clamp(-0.08, 0.08),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        AppText(
          _current.title ?? '',
          key: const ValueKey('year-recap-title'),
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
        AppText(
          '${_current.days} 天读过${_current.author == null || _current.author!.isEmpty ? '' : ' · ${_current.author}'}',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              key: const ValueKey('year-recap-prev'),
              tooltip: '上一本',
              onPressed: _index == 0 ? null : () => _go(_index - 1),
              icon: const Icon(CupertinoIcons.chevron_left),
            ),
            Text('${_index + 1} / ${widget.books.length}'),
            IconButton(
              key: const ValueKey('year-recap-next'),
              tooltip: '下一本',
              onPressed: _index >= widget.books.length - 1
                  ? null
                  : () => _go(_index + 1),
              icon: const Icon(CupertinoIcons.chevron_right),
            ),
          ],
        ),
        if (book != null)
          TextButton(
            onPressed: () => widget.onOpen(_current),
            child: const Text('打开这本书'),
          ),
      ],
    );
  }

  Widget _coverCard(
    StatisticsBookDays entry, {
    required double offset,
    required double scale,
    required double opacity,
    double turns = 0,
  }) {
    final novel =
        entry.book ??
        Novel(
          id: entry.id,
          title: entry.title ?? '',
          author: entry.author ?? '',
          genre: '',
          summary: '',
          colors: const [Color(0xffd8c7a3), Color(0xff6b5a3e)],
        );
    return Transform.translate(
      offset: Offset(offset, 0),
      child: Transform.rotate(
        angle: turns,
        child: Transform.scale(
          scale: scale,
          child: Opacity(
            opacity: opacity,
            child: NovelCover(
              novel,
              key: ValueKey('year-recap-cover-${entry.id}'),
              width: 132,
              height: 188,
            ),
          ),
        ),
      ),
    );
  }
}

String _duration(int seconds) {
  if (seconds < 60) return '$seconds 秒';
  final minutes = seconds ~/ 60;
  if (minutes < 60) return '$minutes 分钟';
  return '${minutes ~/ 60} 小时 ${minutes % 60} 分';
}
