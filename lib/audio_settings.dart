import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:material_ui/material_ui.dart';

import 'audio_storage.dart';

/// Shows one card per [AudioCategory] so the user can choose, preview and
/// remove the stored audio file for each.
class AudioSettings extends StatelessWidget {
  const AudioSettings({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AudioPickerCard(category: AudioCategory.ringtone),
        AudioPickerCard(category: AudioCategory.conversation),
      ],
    );
  }
}

class AudioPickerCard extends StatefulWidget {
  const AudioPickerCard({super.key, required this.category});

  final AudioCategory category;

  @override
  State<AudioPickerCard> createState() => _AudioPickerCardState();
}

class _AudioPickerCardState extends State<AudioPickerCard> {
  final AudioPlayer _player = AudioPlayer();
  StreamSubscription<PlayerState>? _stateSub;

  StoredAudio? _audio;
  bool _loading = true;
  bool _busy = false;
  bool _playing = false;

  @override
  void initState() {
    super.initState();
    _stateSub = _player.onPlayerStateChanged.listen((s) {
      if (mounted) setState(() => _playing = s == PlayerState.playing);
    });
    _load();
  }

  @override
  void dispose() {
    _stateSub?.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final audio = await AudioStorage.load(widget.category);
    if (!mounted) return;
    setState(() {
      _audio = audio;
      _loading = false;
    });
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pick() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      // Stop preview first: the file it is playing is about to be replaced.
      await _player.stop();
      final stored = await AudioStorage.pickAndStore(widget.category);
      if (stored == null) return; // cancelled
      if (!mounted) return;
      setState(() => _audio = stored);
      _toast('${widget.category.label} saved');
    } catch (e) {
      _toast('Could not save audio: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _player.stop();
      await AudioStorage.clear(widget.category);
      if (!mounted) return;
      setState(() => _audio = null);
    } catch (e) {
      _toast('Could not remove audio: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _togglePreview() async {
    final audio = _audio;
    if (audio == null) return;
    try {
      if (_playing) {
        await _player.stop();
      } else {
        await _player.play(DeviceFileSource(audio.path));
      }
    } catch (e) {
      _toast('Could not play audio: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final audio = _audio;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: ListTile(
        leading: Icon(
          widget.category == AudioCategory.ringtone
              ? Icons.ring_volume
              : Icons.record_voice_over,
        ),
        title: Text(widget.category.label),
        subtitle: Text(
          _loading
              ? 'Loading…'
              : audio?.originalName ?? 'No file selected',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (audio != null) ...[
              IconButton(
                tooltip: _playing ? 'Stop' : 'Preview',
                icon: Icon(_playing ? Icons.stop : Icons.play_arrow),
                onPressed: _busy ? null : _togglePreview,
              ),
              IconButton(
                tooltip: 'Remove',
                icon: const Icon(Icons.delete_outline),
                onPressed: _busy ? null : _remove,
              ),
            ],
            IconButton(
              tooltip: audio == null ? 'Choose file' : 'Replace file',
              icon: Icon(audio == null ? Icons.folder_open : Icons.swap_horiz),
              onPressed: _busy ? null : _pick,
            ),
          ],
        ),
      ),
    );
  }
}
