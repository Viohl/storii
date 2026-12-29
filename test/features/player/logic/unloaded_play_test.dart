import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:storii/features/player/logic/audio_handler.dart';
import 'package:storii/features/player/logic/playback_sync_service.dart';
import 'package:storii/features/player/models/app_audio_source.dart';
import 'package:storii/shared/helpers/audio_mime_helper.dart';

import '../../../fakes/fake_audio_player.dart';
import '../../../fakes/fake_playback_history_notifier.dart';
import '../../../fakes/fake_session.dart';
import '../../../helpers/init_globals.dart';

const _hour = Duration(hours: 1);
const _place = Duration(minutes: 25);

AppAudioSource _source(String itemId) => AppAudioSource(
  uri: Uri.file('/book.m4b'),
  type: AudioMimeType.values.first,
  tag: MediaItem(
    id: itemId,
    title: itemId,
    extras: {
      'chapters': <Map<String, dynamic>>[],
      'startOffset': 0,
      'itemId': itemId,
      'totalDuration': _hour.inMicroseconds,
    },
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeAudioPlayer player;
  late AppAudioHandler handler;
  late PlaybackSyncService service;
  late List<Duration> synced;
  late List<Duration?> reloads;

  setUpAll(() async {
    await initGlobals();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.ryanheise.audio_session'),
          (_) async => null,
        );
  });
  tearDownAll(disposeGlobals);

  setUp(() {
    player = FakeAudioPlayer();
    synced = [];
    reloads = [];
    handler = AppAudioHandler(
      player: player,
      speed: 1,
      getSkipForward: () => const Duration(seconds: 30),
      getSkipBackward: () => const Duration(seconds: 10),
      canSeekInOsNotification: () => true,
      canSkipInOsNotification: () => true,
      canSkipChapterInOsNotification: () => false,
      canStopInOsNotification: () => false,
      canSpeedInOsNotification: () => false,
      getInterruptionSkipBackward: () => Duration.zero,
      getInterruptionLongSkipBackward: () => Duration.zero,
      getInterruptionLongSkipThreshold: () => Duration.zero,
      hardwareClickToSkipChapters: () => false,
      loadChildren: (_, [_]) async => [],
      playItem: ({required itemId, episodeId, required autoplay}) async {},
      searchFn: (_, [_]) async => [],
      reloadLast: ({position}) async => reloads.add(position),
    );
    // the session is for item-1, as when the app has just made it
    service = PlaybackSyncService(
      session: fakeBookSession,
      history: FakePlaybackHistoryNotifier(),
      getSyncInterval: () => const Duration(hours: 1),
      getPosition: () => handler.positionFor('item-1', null),
      isPlaying: () => player.isPlaying,
      onSync: (_, position, {closing = false}) async => synced.add(position),
      onClose: () async {},
      onMarkComplete: () async {},
    );
    handler.events.listen((e) {
      if (e == .play) service.onPlay();
      if (e == .pause) service.onPause();
    });
  });
  tearDown(() async => service.dispose());

  Future<bool> load(String item) => handler.setSources(
    [_source(item)],
    initialIndex: 0,
    initialPosition: _place,
  );

  test('loaded book plays and syncs from its place', () async {
    expect(await load('item-1'), isTrue);
    await handler.click();
    await pumpEventQueue();
    expect(player.playCalls, 1);
    expect(synced, [_place]);
    expect(reloads, isEmpty);
  });

  test('play before anything is loaded reloads and saves nothing', () async {
    await handler.click();
    await pumpEventQueue();
    expect(player.playCalls, 0);
    expect(synced, isEmpty);
    expect(reloads, [null]);
  });

  test('play after a failed load reloads and saves nothing', () async {
    player.loadSucceeds = false;
    expect(await load('item-1'), isFalse);
    await pumpEventQueue();
    await handler.click();
    await pumpEventQueue();
    expect(player.playCalls, 0);
    expect(synced, isEmpty);
    expect(reloads, [null]);
  });

  test('a press while loading is kept, not acted on', () async {
    final id = handler.beginLoad();
    await handler.click();
    await pumpEventQueue();
    expect(player.playCalls, 0);
    expect(reloads, isEmpty);
    expect(synced, isEmpty);
    expect(handler.endLoad(id), isTrue);
    expect(handler.isLoading, isFalse);
  });

  test('an older load does not end a newer one', () {
    final first = handler.beginLoad();
    final second = handler.beginLoad();
    handler.endLoad(first);
    expect(handler.isLoading, isTrue);
    handler.endLoad(second);
    expect(handler.isLoading, isFalse);
  });

  test('another book\'s position is never given to this session', () async {
    await load('item-2');
    expect(handler.positionFor('item-2', null), _place);
    expect(handler.positionFor('item-1', null), isNull);
  });

  test('an error midway reloads from where it was', () async {
    await load('item-1');
    await handler.play();
    const later = Duration(minutes: 26);
    await player.seek(later);
    player.fail();
    await pumpEventQueue();
    synced.clear();
    await handler.click();
    await pumpEventQueue();
    expect(reloads, [later]);
    expect(synced, isEmpty);
  });

  test('slow load that becomes ready later can play', () async {
    player.statusAfterLoad = .buffering;
    await load('item-1');
    expect(handler.isLoaded, isFalse);
    player.emit(player.state.copyWith(status: .ready));
    await pumpEventQueue();
    await handler.click();
    await pumpEventQueue();
    expect(player.playCalls, 1);
    expect(synced, [_place]);
  });

  test('play after stop reloads the last book', () async {
    await load('item-1');
    await handler.stop();
    await handler.click();
    expect(reloads, [null]);
  });
}
