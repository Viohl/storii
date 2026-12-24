import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storii/api/abs/abs_api.dart';
import 'package:storii/app/models/user.dart';
import 'package:storii/app/providers/authenticated_user_provider.dart';
import 'package:storii/app/providers/connection_providers.dart';
import 'package:storii/app/providers/settings_provider.dart';
import 'package:storii/features/downloads/logic/downloads_provider.dart';
import 'package:storii/features/item/logic/item_detail_provider.dart';
import 'package:storii/storage/local/downloaded_items_store.dart';

final _item = LibraryItem(
  id: 'item-1',
  libraryId: 'library-1',
  addedAt: DateTime(2026),
  updatedAt: DateTime(2026),
  isMissing: false,
  mediaType: .book,
  media: const .book(
    id: 'item-1',
    metadata: .book(title: 'A book'),
  ),
);

class _Store extends DownloadedItemsStore {
  new(this.item);
  final LibraryItem? item;

  @override
  Future<LibraryItem?> get(String id) async => item;
}

void main() {
  test('a downloaded item opens while the server does not answer', () {
    fakeAsync((async) {
      final container = ProviderContainer(
        overrides: [
          downloadedItemsStoreProvider.overrideWithValue(_Store(_item)),
          downloadItemProvider('item-1').overrideWithValue(null),
          serverUrlProvider.overrideWithValue(null),
          currentUserProvider.overrideWithValue(null),
          // not known to be offline yet, as just after a cold start
          isServerOfflineProvider.overrideWithValue(false),
          authenticatedUserProvider.overrideWith(
            (ref) => Completer<UserDomain>().future,
          ),
        ],
      );
      LibraryItem? shown;
      container.listen(itemDetailProvider('item-1'), (_, next) {
        shown = next.value;
      }, fireImmediately: true);
      async.elapse(downloadedItemPatience + const Duration(seconds: 1));
      expect(shown, same(_item));
      container.dispose();
      async.flushTimers();
    });
  });
}
