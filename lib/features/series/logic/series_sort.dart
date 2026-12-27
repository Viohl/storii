import 'package:storii/api/abs/abs_api.dart';

extension SeriesLastPlayedX on Series {
  /// When any of its books was last listened to or read.
  DateTime? get lastPlayed => books
      .map((b) => b.userMediaProgress?.lastUpdate)
      .nonNulls
      .fold<DateTime?>(
        null,
        (latest, at) => latest == null || at.isAfter(latest) ? at : latest,
      );
}

/// Series never played stay last either way, in the order they came in.
List<Series> sortByLastPlayed(List<Series> series, {required bool ascending}) {
  final played = <(DateTime, int, Series)>[];
  final unplayed = <Series>[];
  for (final (index, s) in series.indexed) {
    final at = s.lastPlayed;
    at == null ? unplayed.add(s) : played.add((at, index, s));
  }
  played.sort((a, b) {
    final byDate = ascending ? a.$1.compareTo(b.$1) : b.$1.compareTo(a.$1);
    return byDate != 0 ? byDate : a.$2.compareTo(b.$2);
  });
  return [...played.map((p) => p.$3), ...unplayed];
}

/// Every page of the list, for a sort that needs all of it.
Future<List<Series>> fetchAllSeries(
  Future<SeriesResponse> Function(int page) fetch,
) async {
  final all = <Series>[];
  for (var page = 0; ; page++) {
    final response = await fetch(page);
    all.addAll(response.results);
    if (response.results.isEmpty || all.length >= response.total) return all;
  }
}
