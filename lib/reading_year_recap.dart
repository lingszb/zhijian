import 'catalog.dart';
import 'library_state.dart';
import 'offline_repository.dart';
import 'reading_statistics_data.dart';

/// Calendar-year reading recap built only from recorded activity.
class ReadingYearRecap {
  ReadingYearRecap({
    required LibraryState state,
    required NovelRepository repository,
    required DateTime now,
    int? year,
  }) : year = year ?? now.year,
       snapshotAt = now {
    final today = statisticsDay(now);
    final start = DateTime(this.year, 1, 1);
    final end = this.year == today.year ? today : DateTime(this.year, 12, 31);
    if (today.isBefore(start)) {
      throw ArgumentError.value(this.year, 'year', 'Year has not started');
    }
    final period =
        DateTime.utc(
          end.year,
          end.month,
          end.day,
        ).difference(DateTime.utc(start.year, start.month, start.day)).inDays +
        1;
    data = ReadingStatisticsData(
      state: state,
      repository: repository,
      now: end,
      snapshotAt: now,
      period: period,
    );
    books = List.unmodifiable([
      for (final entry in data.booksByReadingDays)
        if (entry.title != null && entry.title!.trim().isNotEmpty) entry,
    ]);
    featured = books.where((book) => book.book != null).firstOrNull;
  }

  final int year;
  final DateTime snapshotAt;
  late final ReadingStatisticsData data;
  late final List<StatisticsBookDays> books;
  late final StatisticsBookDays? featured;

  bool get hasRecordedDays => data.activeDays > 0;
  int get recordedSeconds => data.periodSeconds;
  int get activeDays => data.activeDays;
  int get bookCount => data.periodBooks;
}

/// Years that can be opened: the current year, plus any earlier year with records.
List<int> recapYears(LibraryState state, DateTime now) {
  final years = <int>{now.year};
  for (final day in state.readingActivity.days) {
    if (day.date.year <= now.year) years.add(day.date.year);
  }
  final list = years.toList()..sort((a, b) => b.compareTo(a));
  return List.unmodifiable(list);
}

Novel? recapBook(LibraryState state, NovelRepository repository, int id) {
  if (repository case final OfflineNovelRepository offline) {
    final local = offline.local?.book(id) ?? offline.cache.book(id)?.novel;
    if (local != null) return local;
  }
  return state.cachedNovel(id);
}
