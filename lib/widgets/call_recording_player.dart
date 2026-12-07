import 'dart:async';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

/// Inline in-app player for a call recording.
///
/// The backend hands out a 30-minute SIGNED recording URL (see
/// StaffController::callRecording) — a plain GET with no Bearer token,
/// so just_audio can stream it directly. This mirrors the call panel
/// website, which plays recordings with an inline `<audio>` element
/// (calls.php `.cl-audio`), instead of opening an external app.
///
/// - The audio is loaded lazily on the first play tap, not when the
///   list renders: a long list must not spin up a player per row,
///   and the 30-minute signed window should not be burned before
///   the staff member presses play.
/// - Only one recording plays at a time: starting one pauses any
///   other [CallRecordingPlayer] on screen.
/// - A signed URL that has expired (or a PBX miss) fails the load
///   and shows an honest error with a refresh hint, never a spinner
///   forever or a dead button.
/// - No recording column exists anywhere — callers render this
///   widget only when `recording_url` is non-empty; with no URL
///   they show a disabled 'No recording' button instead.
class CallRecordingPlayer extends StatefulWidget {
  const CallRecordingPlayer({
    super.key,
    required this.url,
    this.label = 'recording',
  });

  /// Signed recording URL from the backend (`recording_url`).
  final String url;

  /// Human label used in the error text (guardian name).
  final String label;

  @override
  State<CallRecordingPlayer> createState() => _CallRecordingPlayerState();
}

class _CallRecordingPlayerState extends State<CallRecordingPlayer> {
  /// The player currently playing, if any — starting another player
  /// pauses this one so two recordings never overlap.
  static AudioPlayer? _activePlayer;

  AudioPlayer? _player;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration?>? _durationSub;
  StreamSubscription<PlayerState>? _stateSub;

  bool _loaded = false;
  bool _loading = false;
  bool _playing = false;
  bool _loadFailed = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;

  @override
  void didUpdateWidget(CallRecordingPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) _reset();
  }

  @override
  void dispose() {
    _cancelStreams();
    if (_activePlayer == _player) _activePlayer = null;
    _player?.dispose();
    super.dispose();
  }

  void _cancelStreams() {
    _positionSub?.cancel();
    _durationSub?.cancel();
    _stateSub?.cancel();
    _positionSub = null;
    _durationSub = null;
    _stateSub = null;
  }

  void _reset() {
    _cancelStreams();
    if (_activePlayer == _player) _activePlayer = null;
    _player?.dispose();
    _player = null;
    _loaded = false;
    _loading = false;
    _playing = false;
    _loadFailed = false;
    _position = Duration.zero;
    _duration = Duration.zero;
  }

  Future<void> _togglePlay() async {
    if (_loading) return;
    if (_loadFailed) {
      // Retry once with a fresh load attempt (the signed URL may
      // have been re-issued by a pull-to-refresh meanwhile).
      setState(() => _loadFailed = false);
    }
    if (!_loaded) {
      setState(() => _loading = true);
      try {
        final player = AudioPlayer();
        _positionSub = player.positionStream.listen((p) {
          if (mounted) setState(() => _position = p);
        });
        _durationSub = player.durationStream.listen((d) {
          if (mounted && d != null) setState(() => _duration = d);
        });
        _stateSub = player.playerStateStream.listen((s) {
          if (!mounted) return;
          setState(() => _playing = s.playing);
          if (s.processingState == ProcessingState.completed) {
            setState(() => _position = Duration.zero);
            player.seek(Duration.zero);
            player.pause();
          }
        });
        await player.setUrl(widget.url);
        _player = player;
        _loaded = true;
      } catch (_) {
        _cancelStreams();
        if (mounted) {
          setState(() {
            _loading = false;
            _loadFailed = true;
          });
        }
        return;
      }
      if (!mounted) return;
      setState(() => _loading = false);
    }
    final player = _player;
    if (player == null) return;
    if (_playing) {
      await player.pause();
      if (_activePlayer == player) _activePlayer = null;
    } else {
      // Pause whatever else is playing, then start this one.
      final other = _activePlayer;
      if (other != null && other != player) await other.pause();
      _activePlayer = player;
      await player.play();
    }
  }

  Future<void> _seek(double value) async {
    final player = _player;
    if (player == null || !_loaded) return;
    await player.seek(Duration(milliseconds: value.round()));
  }

  static String _fmt(Duration d) {
    final total = d.inSeconds;
    final minutes = total ~/ 60;
    final seconds = total % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_loadFailed) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: theme.colorScheme.errorContainer.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            const Icon(Icons.error_outline, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Recording unavailable for ${widget.label} — pull to refresh for a fresh link.',
                style: const TextStyle(fontSize: 12),
              ),
            ),
            TextButton(
              onPressed: _togglePlay,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }
    final max = _duration.inMilliseconds.toDouble();
    final value = _position.inMilliseconds.toDouble().clamp(0.0, max);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(
        border: Border.all(color: theme.dividerColor),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: _togglePlay,
            icon: _loading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(_playing ? Icons.pause_circle : Icons.play_circle,
                    size: 32),
            tooltip: _playing ? 'Pause recording' : 'Play recording',
          ),
          Expanded(
            child: Slider(
              value: max > 0 ? value : 0,
              max: max > 0 ? max : 1,
              onChanged: _loaded ? _seek : null,
            ),
          ),
          Text(
            '${_fmt(_position)} / ${_loaded ? _fmt(_duration) : '--:--'}',
            style: const TextStyle(fontSize: 12),
          ),
          const SizedBox(width: 8),
        ],
      ),
    );
  }
}
