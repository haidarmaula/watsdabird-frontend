import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_sound/flutter_sound.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path/path.dart' as p;
import 'package:file_picker/file_picker.dart';

class RecordPage extends StatefulWidget {
  const RecordPage({super.key});

  static void Function()? importAudioCallback;
  static void Function()? enterDeleteModeCallback;

  @override
  State<RecordPage> createState() => _RecordPageState();
}

class _RecordPageState extends State<RecordPage> {
  final _recorder = FlutterSoundRecorder();
  final _player = FlutterSoundPlayer();
  List<FileSystemEntity> _audioFiles = [];
  final Set<String> _selectedForDelete = {};

  String? _filePath;
  String? _currentlyPlayingPath;

  bool _isReady = false;
  bool _isRecording = false;
  bool _isPlaying = false;
  bool _isDeleteMode = false;

  Duration _recordingDuration = Duration.zero;
  Duration _playbackPosition = Duration.zero;
  Duration _playbackTotal = Duration.zero;

  StreamSubscription<PlaybackDisposition>? _playerSub;
  Timer? _recordTimer;

  @override
  void initState() {
    super.initState();
    _initAudio();
    RecordPage.importAudioCallback = _importAudio;
    RecordPage.enterDeleteModeCallback =
        () => setState(() => _isDeleteMode = true);
  }

  Future<void> _initAudio() async {
    final micStatus = await Permission.microphone.request();
    if (!micStatus.isGranted) return;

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

    await _loadAudioFiles();
    setState(() => _isReady = true);
  }

  Future<void> _loadAudioFiles() async {
    final dir = await getApplicationDocumentsDirectory();
    final files =
        dir
            .listSync()
            .where(
              (f) =>
                  f.path.endsWith('.aac') ||
                  f.path.endsWith('.mp3') ||
                  f.path.endsWith('.wav'),
            )
            .toList();

    files.sort(
      (a, b) => File(
        b.path,
      ).lastModifiedSync().compareTo(File(a.path).lastModifiedSync()),
    );

    setState(() => _audioFiles = files);
  }

  Future<void> _startRecording() async {
    final dir = await getApplicationDocumentsDirectory();
    _filePath = '${dir.path}/${DateTime.now().millisecondsSinceEpoch}.aac';
    await _recorder.startRecorder(toFile: _filePath, codec: Codec.aacADTS);
    _recordTimer?.cancel();
    _recordTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() => _recordingDuration += const Duration(seconds: 1)),
    );
    setState(() => _isRecording = true);
  }

  Future<void> _stopRecording() async {
    await _recorder.stopRecorder();
    _recordTimer?.cancel();
    setState(() {
      _isRecording = false;
      _recordingDuration = Duration.zero;
    });
    await _loadAudioFiles();
  }

  Future<void> _startPlayback(String path) async {
    await _player.startPlayer(
      fromURI: path,
      codec: Codec.aacADTS,
      whenFinished:
          () => setState(() {
            _isPlaying = false;
            _currentlyPlayingPath = null;
            _playbackPosition = Duration.zero;
          }),
    );
    setState(() {
      _isPlaying = true;
      _currentlyPlayingPath = path;
    });
  }

  Future<void> _pausePlayback() async => setState(() {
    _player.pausePlayer();
    _isPlaying = false;
  });

  Future<void> _stopPlayback() async => setState(() {
    _player.stopPlayer();
    _isPlaying = false;
    _currentlyPlayingPath = null;
    _playbackPosition = Duration.zero;
  });

  Future<void> _importAudio() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.audio);
    if (result == null || result.files.first.path == null) return;

    final srcFile = File(result.files.first.path!);
    final dir = await getApplicationDocumentsDirectory();
    final dstPath =
        '${dir.path}/${DateTime.now().millisecondsSinceEpoch}_${p.basename(srcFile.path)}';

    await srcFile.copy(dstPath);
    await _loadAudioFiles();
    _snack('Audio berhasil diimpor');
  }

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _deleteSelectedFiles() async {
    for (final path in _selectedForDelete) {
      if (_currentlyPlayingPath == path) {
        await _stopPlayback();
      }
      try {
        await File(path).delete();
      } catch (_) {}
    }
    _selectedForDelete.clear();
    setState(() {
      _isDeleteMode = false;
    });
    await _loadAudioFiles();
  }

  String _formatDuration(Duration d) =>
      '${d.inMinutes.remainder(60).toString().padLeft(2, '0')}:${d.inSeconds.remainder(60).toString().padLeft(2, '0')}';

  Widget _buildPlaybackProgress() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      LinearProgressIndicator(
        value:
            _playbackTotal.inMilliseconds > 0
                ? _playbackPosition.inMilliseconds /
                    _playbackTotal.inMilliseconds
                : 0,
        minHeight: 6,
      ),
      const SizedBox(height: 4),
      Text(
        '${_formatDuration(_playbackPosition)} / ${_formatDuration(_playbackTotal)}',
      ),
    ],
  );

  Widget _buildAudioCard(FileSystemEntity file) {
    final path = file.path;
    final name = p.basename(path);
    final isPlaying = _currentlyPlayingPath == path;
    final isSelected = _selectedForDelete.contains(path);

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
      child: ListTile(
        leading:
            _isDeleteMode
                ? Checkbox(
                  value: isSelected,
                  onChanged:
                      (val) => setState(() {
                        val == true
                            ? _selectedForDelete.add(path)
                            : _selectedForDelete.remove(path);
                      }),
                )
                : const Icon(Icons.audiotrack, color: Colors.teal),
        title: Text(name, overflow: TextOverflow.ellipsis),
        subtitle: isPlaying ? _buildPlaybackProgress() : null,
        trailing:
            !_isDeleteMode
                ? IconButton(
                  icon: Icon(
                    isPlaying && _isPlaying ? Icons.pause : Icons.play_arrow,
                  ),
                  onPressed: () async {
                    if (_isPlaying && isPlaying) {
                      await _pausePlayback();
                    } else {
                      if (_isPlaying) await _stopPlayback();
                      await _startPlayback(path);
                    }
                  },
                )
                : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child:
                _audioFiles.isEmpty
                    ? const Center(child: Text('Belum ada rekaman'))
                    : ListView.builder(
                      itemCount: _audioFiles.length,
                      itemBuilder:
                          (context, index) =>
                              _buildAudioCard(_audioFiles[index]),
                    ),
          ),
          const SizedBox(height: 12),
          if (_isDeleteMode)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  ElevatedButton.icon(
                    onPressed: _deleteSelectedFiles,
                    icon: const Icon(Icons.delete),
                    label: const Text('Hapus'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.redAccent,
                    ),
                  ),
                  TextButton(
                    onPressed:
                        () => setState(() {
                          _selectedForDelete.clear();
                          _isDeleteMode = false;
                        }),
                    child: const Text('Batal'),
                  ),
                ],
              ),
            )
          else
            Column(
              children: [
                Text(
                  _formatDuration(_recordingDuration),
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed:
                      !_isReady
                          ? null
                          : _isRecording
                          ? _stopRecording
                          : _startRecording,
                  style: ElevatedButton.styleFrom(
                    shape: const CircleBorder(),
                    padding: const EdgeInsets.all(20),
                    backgroundColor:
                        _isRecording ? Colors.redAccent : Colors.teal,
                  ),
                  child: Icon(
                    _isRecording ? Icons.stop : Icons.mic,
                    size: 32,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
