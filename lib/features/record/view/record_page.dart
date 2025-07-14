import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_sound/flutter_sound.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path/path.dart' as p;

class RecordPage extends StatefulWidget {
  const RecordPage({super.key});

  @override
  State<RecordPage> createState() => _RecordPageState();
}

class _RecordPageState extends State<RecordPage> {
  final _recorder = FlutterSoundRecorder();
  final _player = FlutterSoundPlayer();
  StreamSubscription<PlaybackDisposition>? _playerSub;

  List<FileSystemEntity> _audioFiles = [];
  String? _filePath;
  String? _currentlyPlayingPath;

  bool _isReady = false;
  bool _isRecording = false;
  bool _isPlaying = false;

  Duration _recordingDuration = Duration.zero;
  Duration _playbackPosition = Duration.zero;
  Duration _playbackTotal = Duration.zero;

  Timer? _recordTimer;

  @override
  void initState() {
    super.initState();
    _initRecorderAndPlayer();
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _playerSub?.cancel();
    _recorder.closeRecorder();
    _player.closePlayer();
    super.dispose();
  }

  Future<void> _initRecorderAndPlayer() async {
    final micStatus = await Permission.microphone.request();
    if (!micStatus.isGranted) throw Exception('Microphone permission denied');

    await _recorder.openRecorder();
    await _player.openPlayer();
    _player.setSubscriptionDuration(const Duration(milliseconds: 200));

    _playerSub = _player.onProgress!.listen((event) {
      if (!mounted) return;
      setState(() {
        _playbackPosition = event.position;
        _playbackTotal = event.duration;
      });
    });

    await _refreshAudioFiles();
    setState(() => _isReady = true);
  }

  Future<void> _startRecording() async {
    final dir = await getApplicationDocumentsDirectory();
    _filePath = '${dir.path}/${DateTime.now().millisecondsSinceEpoch}.aac';

    await _recorder.startRecorder(toFile: _filePath, codec: Codec.aacADTS);
    _recordTimer?.cancel();

    setState(() {
      _isRecording = true;
      _recordingDuration = Duration.zero;
    });

    _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _recordingDuration += const Duration(seconds: 1));
    });
  }

  Future<void> _stopRecording() async {
    await _recorder.stopRecorder();
    _recordTimer?.cancel();

    setState(() {
      _isRecording = false;
      _recordingDuration = Duration.zero;
    });

    await _refreshAudioFiles();
  }

  Future<void> _startPlayback(String path) async {
    final file = File(path);
    if (!file.existsSync()) return;

    await _player.startPlayer(
      fromURI: path,
      codec: Codec.aacADTS,
      whenFinished: () {
        if (!mounted) return;
        setState(() {
          _isPlaying = false;
          _currentlyPlayingPath = null;
          _playbackPosition = Duration.zero;
        });
      },
    );

    setState(() {
      _isPlaying = true;
      _currentlyPlayingPath = path;
    });
  }

  Future<void> _pausePlayback() async {
    await _player.pausePlayer();
    setState(() => _isPlaying = false);
  }

  Future<void> _stopPlayback() async {
    await _player.stopPlayer();
    setState(() {
      _isPlaying = false;
      _currentlyPlayingPath = null;
      _playbackPosition = Duration.zero;
    });
  }

  Future<void> _refreshAudioFiles() async {
    final dir = await getApplicationDocumentsDirectory();
    final files =
        dir
            .listSync()
            .where(
              (file) =>
                  file.path.endsWith('.aac') ||
                  file.path.endsWith('.mp3') ||
                  file.path.endsWith('.wav'),
            )
            .toList();

    files.sort(
      (a, b) => File(
        b.path,
      ).lastModifiedSync().compareTo(File(a.path).lastModifiedSync()),
    );
    setState(() => _audioFiles = files);
  }

  Future<void> _confirmDelete(FileSystemEntity file) async {
    final fileName = p.basename(file.path);
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Konfirmasi Hapus'),
            content: Text('Apakah Anda yakin ingin menghapus "$fileName"?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Batal'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Hapus', style: TextStyle(color: Colors.red)),
              ),
            ],
          ),
    );

    if (shouldDelete == true) {
      if (_isPlaying && _currentlyPlayingPath == file.path) {
        await _stopPlayback();
      }
      try {
        await File(file.path).delete();
        await _refreshAudioFiles();
      } catch (e) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal menghapus file: $e')));
      }
    }
  }

  String _formatDuration(Duration d) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    return '${twoDigits(d.inMinutes.remainder(60))}:${twoDigits(d.inSeconds.remainder(60))}';
  }

  Widget _buildAudioCard(FileSystemEntity file) {
    final fileName = p.basename(file.path);
    final isPlayingThis = _currentlyPlayingPath == file.path;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            ListTile(
              leading: const Icon(Icons.audiotrack),
              title: Text(fileName),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(
                      isPlayingThis && _isPlaying
                          ? Icons.pause
                          : Icons.play_arrow,
                    ),
                    onPressed: () async {
                      if (_isPlaying && isPlayingThis) {
                        await _pausePlayback();
                      } else {
                        if (_isPlaying) await _stopPlayback();
                        await _startPlayback(file.path);
                      }
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: () => _confirmDelete(file),
                  ),
                ],
              ),
            ),
            if (isPlayingThis)
              Column(
                children: [
                  LinearProgressIndicator(
                    value:
                        _playbackTotal.inMilliseconds > 0
                            ? _playbackPosition.inMilliseconds /
                                _playbackTotal.inMilliseconds
                            : 0,
                    minHeight: 6,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${_formatDuration(_playbackPosition)} / ${_formatDuration(_playbackTotal)}',
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 16),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Rekaman Suara',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ),
        Expanded(
          child:
              _audioFiles.isEmpty
                  ? const Center(child: Text('Tidak ada rekaman suara'))
                  : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _audioFiles.length,
                    itemBuilder:
                        (context, index) => _buildAudioCard(_audioFiles[index]),
                  ),
        ),
        Text(
          _formatDuration(_recordingDuration),
          style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed:
              !_isReady
                  ? null
                  : _isRecording
                  ? _stopRecording
                  : _startRecording,
          style: ElevatedButton.styleFrom(
            shape: const CircleBorder(),
            padding: const EdgeInsets.all(24),
          ),
          child: Icon(
            _isRecording ? Icons.stop : Icons.mic,
            size: 48,
            color: _isRecording ? Colors.red : Colors.blue,
          ),
        ),
        const SizedBox(height: 36),
      ],
    );
  }
}
