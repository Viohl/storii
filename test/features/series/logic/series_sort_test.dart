import 'package:flutter_test/flutter_test.dart';
import 'package:storii/api/abs/abs_api.dart';
import 'package:storii/app/models/enums.dart';
import 'package:storii/features/library/logic/library_filters_provider.dart';
import 'package:storii/features/series/logic/series_sort.dart';

LibraryItem _book(String id, DateTime? lastPlayed) => LibraryItem(
  id: id,
  libraryId: 'library-1',
  addedAt: DateTime(2026),
  updatedAt: DateTime(2026),
  isMissing: false,
  mediaType: .book,
  media: .book(
    id: id,
    metadata: .book(title: id),
  ),
  userMediaProgress: lastPlayed == null
      ? null
      : MediaProgress(id: id, libraryItemId: id, lastUpdate: lastPlayed),
);

Series _series(String name, List<DateTime?> lastPlayed) => Series(
  id: name,
  name: name,
  books: [for (final (i, at) in lastPlayed.indexed) _book('$name-$i', at)],
);

List<String> _names(List<Series> series) => series.map((s) => s.name).toList();

void main() {
  final series = [
    _series('Alera', [null, null]),
    _series('Eminence', [DateTime(2026, 12, 20), DateTime(2026, 12, 26), null]),
    _series('Skeleton', [DateTime(2026, 12, 27)]),
    _series('Thorns', [DateTime(2026, 11)]),
    _series('Zorian', []),
  ];

  test('newest first, going by the last book played', () {
    expect(_names(sortByLastPlayed(series, ascending: false)), [
      'Skeleton',
      'Eminence',
      'Thorns',
      'Alera',
      'Zorian',
    ]);
  });

  test('oldest first still keeps series never played last', () {
    expect(_names(sortByLastPlayed(series, ascending: true)), [
      'Thorns',
      'Eminence',
      'Skeleton',
      'Alera',
      'Zorian',
    ]);
  });

  test('every page is fetched', () async {
    final pages = <int>[];
    final all = await fetchAllSeries((page) async {
      pages.add(page);
      return SeriesResponse(
        results: series.skip(page * 2).take(2).toList(),
        total: series.length,
        limit: 2,
        page: page,
        sortDesc: false,
        minified: false,
        include: '',
      );
    });
    expect(pages, [0, 1, 2]);
    expect(_names(all), _names(series));
  });

  test('the server is asked for a sort it knows', () {
    final params = const FilterState(
      sortType: SeriesSort.lastPlayed,
      sortAscending: false,
    ).toSeriesParams();
    expect(params.sort, 'name');
    expect(params.desc, isFalse);
  });
}
