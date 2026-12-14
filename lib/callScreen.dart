import 'package:audioplayers/audioplayers.dart';
import 'package:material_ui/material_ui.dart';

import 'audio_storage.dart';

/// Simple fake incoming-call screen that uses the audio files chosen on the
/// home screen: the ringtone loops until the call is answered, then the
/// recorded conversation plays once.
class FakeCallScreen extends StatefulWidget {
  const FakeCallScreen({super.key});

  @override
  State<FakeCallScreen> createState() => _FakeCallScreenState();
}

class _FakeCallScreenState extends State<FakeCallScreen> {
  final AudioPlayer _player = AudioPlayer();
  bool _answered = false;

  @override
  void initState() {
    super.initState();
    _startRinging();
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _startRinging() async {
    final ringtone = await AudioStorage.load(AudioCategory.ringtone);
    if (ringtone == null || !mounted) return;
    await _player.setReleaseMode(ReleaseMode.loop);
    await _player.play(DeviceFileSource(ringtone.path));
  }

  Future<void> _answer() async {
    setState(() => _answered = true);
    await _player.stop();
    final conversation = await AudioStorage.load(AudioCategory.conversation);
    if (conversation == null || !mounted) return;
    await _player.setReleaseMode(ReleaseMode.stop);
    await _player.play(DeviceFileSource(conversation.path));
  }

  Future<void> _hangUp() async {
    await _player.stop();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color.fromARGB(255, 28, 32, 44),
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(flex: 2),
            const Text(
              'Incoming call',
              style: TextStyle(fontSize: 28, color: Colors.white),
            ),
            const SizedBox(height: 8),
            Text(
              _answered ? 'Connected' : 'Ringing…',
              style: const TextStyle(fontSize: 16, color: Colors.white70),
            ),
            const Spacer(flex: 3),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                FloatingActionButton(
                  heroTag: 'hangup',
                  backgroundColor: Colors.red,
                  onPressed: _hangUp,
                  child: const Icon(Icons.call_end, color: Colors.white),
                ),
                if (!_answered)
                  FloatingActionButton(
                    heroTag: 'answer',
                    backgroundColor: Colors.green,
                    onPressed: _answer,
                    child: const Icon(Icons.call, color: Colors.white),
                  ),
              ],
            ),
            const SizedBox(height: 48),
          ],
        ),
      ),
    );
  }
}
