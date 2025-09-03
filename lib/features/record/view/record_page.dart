import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_sound/flutter_sound.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path/path.dart' as p;
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

import 'analysis_result_page.dart'; // <- Halaman baru untuk hasil analisis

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
    final dstPath = '${dir.path}/${p.basename(srcFile.path)}';

    await srcFile.copy(dstPath);
    await _loadAudioFiles();
    _snack('Audio berhasil diimpor');
  }

  Future<void> _analyzeAudio(File file) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (_) => const Center(
            child: CircularProgressIndicator(color: Colors.teal),
          ),
    );

    final uri = Uri.parse(
      'https://watsdabird-backend-production.up.railway.app/predict',
      // 'http://192.168.0.129:5000/predict',
    );
    final request = http.MultipartRequest('POST', uri)
      ..files.add(await http.MultipartFile.fromPath('file', file.path));

    try {
      final response = await request.send();
      final respStr = await response.stream.bytesToString();
      Navigator.pop(context); // close loading

      if (response.statusCode == 200) {
        final data = json.decode(respStr);
        final prediction = data['prediction'];
        final probs = data['probabilities'] as Map<String, dynamic>;

        Navigator.push(
          context,
          MaterialPageRoute(
            builder:
                (_) => AnalysisResultPage(
                  prediction: prediction,
                  probabilities: probs,
                ),
          ),
        );
      } else {
        _snack('Gagal menganalisis audio: ${response.statusCode}');
      }
    } catch (e) {
      Navigator.pop(context);
      _snack('Error: $e');
    }
  }

  void _snack(String msg) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(msg),
      backgroundColor: Colors.teal,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
  );

  Future<void> _deleteSelectedFiles() async {
    for (final path in _selectedForDelete) {
      if (_currentlyPlayingPath == path) await _stopPlayback();
      try {
        await File(path).delete();
      } catch (_) {}
    }
    _selectedForDelete.clear();
    setState(() => _isDeleteMode = false);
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
        backgroundColor: Colors.grey.shade200,
        valueColor: const AlwaysStoppedAnimation<Color>(Colors.teal),
      ),
      const SizedBox(height: 4),
      Text(
        '${_formatDuration(_playbackPosition)} / ${_formatDuration(_playbackTotal)}',
        style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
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
                  activeColor: Colors.teal,
                  onChanged:
                      (val) => setState(() {
                        val == true
                            ? _selectedForDelete.add(path)
                            : _selectedForDelete.remove(path);
                      }),
                )
                : const Icon(Icons.audiotrack, color: Colors.teal),
        title: Text(
          name,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
        subtitle: isPlaying ? _buildPlaybackProgress() : null,
        trailing:
            !_isDeleteMode
                ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: Icon(
                        isPlaying && _isPlaying
                            ? Icons.pause
                            : Icons.play_arrow,
                        color: Colors.teal,
                      ),
                      onPressed: () async {
                        if (_isPlaying && isPlaying) {
                          await _pausePlayback();
                        } else {
                          if (_isPlaying) await _stopPlayback();
                          await _startPlayback(path);
                        }
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.analytics, color: Colors.teal),
                      onPressed: () => _analyzeAudio(File(path)),
                    ),
                  ],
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
                    ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.audiotrack,
                            size: 64,
                            color: Colors.grey.shade400,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Belum ada rekaman',
                            style: TextStyle(
                              fontSize: 18,
                              color: Colors.grey.shade600,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    )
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
                    icon: const Icon(Icons.delete, color: Colors.white),
                    label: const Text('Hapus'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.redAccent,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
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
                    color: Colors.teal,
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
                    elevation: 4,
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
