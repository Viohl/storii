import 'dart:async';

import 'package:storii/features/player/models/app_audio_player.dart';
import 'package:storii/features/player/models/app_audio_source.dart';
import 'package:storii/features/player/models/app_playback_error.dart';
import 'package:storii/features/player/models/app_playback_state.dart';

class FakeAudioPlayer implements AppAudioPlayer {
  final _states = StreamController<AppPlaybackState>.broadcast();
  AppPlaybackState _state = const AppPlaybackState();
  bool loadSucceeds = true;
  AppPlaybackStatus statusAfterLoad = .ready;
  int playCalls = 0;
  int loadCalls = 0;

  void emit(AppPlaybackState state) {
    _state = state.copyWith(error: null);
    _states.add(state);
  }

  void fail() =>
      emit(_state.copyWith(status: .error, error: AppPlaybackError.network));

  @override
  AppPlaybackState get state => _state;
  @override
  int? get index => _state.index;
  @override
  Duration get position => _state.position;
  @override
  double get speed => 1;
  @override
  bool get isPlaying => _state.isPlaying;
  @override
  Stream<AppPlaybackState> get stateStream => _states.stream;
  @override
  Stream<Duration> get positionStream => const Stream.empty();
  @override
  Stream<double> get volumeStream => const Stream.empty();
  @override
  Stream<double> get speedStream => const Stream.empty();

  @override
  Future<bool> setAudioSources(
    List<AppAudioSource> sources, {
    required int initialIndex,
    required Duration initialPosition,
  }) async {
    loadCalls++;
    if (!loadSucceeds) {
      // as just_audio does: the playlist is set, the position is not
      emit(const AppPlaybackState(index: 0, status: .buffering));
      fail();
      return false;
    }
    emit(
      AppPlaybackState(
        index: initialIndex,
        position: initialPosition,
        status: statusAfterLoad,
      ),
    );
    return true;
  }

  @override
  Future<void> play() async {
    playCalls++;
    emit(_state.copyWith(isPlaying: true));
  }

  @override
  Future<void> pause() async => emit(_state.copyWith(isPlaying: false));
  @override
  Future<void> stop() async => emit(const AppPlaybackState());
  @override
  Future<void> seek(Duration position, {int? index}) async =>
      emit(_state.copyWith(position: position, index: index ?? _state.index));
  @override
  Future<void> setSpeed(double speed) async {}
  @override
  Future<void> setVolume(double volume) async {}
  @override
  Future<void> dispose() => _states.close();
}
