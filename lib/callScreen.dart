import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/widgets.dart';
import 'package:file_picker/file_picker.dart';

class FakeCallScreen extends StatefulWidget {
  const new({super.key});

  @override
  State<FakeCallScreen> createState() => _FakeCallScreenState();
}

class _FakeCallScreenState extends State<FakeCallScreen> {
  final FakeCAll _fakeCAll = FakeCall();
  String? _audioPath;


  @override
  void dispose() {
    _fakeCAll.dispose();
  super.dispose();
  }

  Future<void> playAudio(String filePath) async {
    DeviceFileSource deviceFileSource = DeviceFileSource(filePath);
    _fakeCAll.play(deviceFileSource);
  }

  Future<void> stopAudio()async {
    _fakeCAll.stop();
  }

  Future<void> pickAudioFile() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles()
  }
}