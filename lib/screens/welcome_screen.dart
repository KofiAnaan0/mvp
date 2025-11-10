import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:http/http.dart' as http;
import 'package:starter/screens/ai_screen.dart';
import 'dart:convert';
import 'dart:io';
import 'recording_screen.dart';

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key, required this.title});

  final String title;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  String? _selectedFileName;
  String? _selectedFilePath;
  bool _isTranscribing = false;

  // TODO: Replace with your actual AssemblyAI API key from https://www.assemblyai.com/
  // Example: static const String _assemblyAiApiKey = 'abc123def456ghi789jkl';
  static const String _assemblyAiApiKey = '2ad843acef1c44daa992c7ca27880962';

  Future<void> _checkMicrophonePermissionAndRecord() async {
    // Check current permission status
    PermissionStatus status = await Permission.microphone.status;

    if (status.isGranted) {
      // Permission already granted, navigate to recording screen
      _navigateToRecordingScreen();
    } else if (status.isDenied) {
      // Request permission
      PermissionStatus result = await Permission.microphone.request();
      
      if (result.isGranted) {
        // Permission granted, navigate to recording screen
        _navigateToRecordingScreen();
      } else if (result.isDenied) {
        // Permission denied
        _showPermissionDeniedDialog();
      } else if (result.isPermanentlyDenied) {
        // Permission permanently denied, show dialog to open settings
        _showPermissionPermanentlyDeniedDialog();
      }
    } else if (status.isPermanentlyDenied) {
      // Permission permanently denied, show dialog to open settings
      _showPermissionPermanentlyDeniedDialog();
    }
  }

  void _navigateToRecordingScreen() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const RecordingScreen(),
      ),
    );
  }

  void _showPermissionDeniedDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Microphone Permission Required'),
          content: const Text(
            'This app needs access to your microphone to record audio. Please grant permission to continue.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _checkMicrophonePermissionAndRecord();
              },
              child: const Text('Try Again'),
            ),
          ],
        );
      },
    );
  }

  void _showPermissionPermanentlyDeniedDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Microphone Permission Required'),
          content: const Text(
            'Microphone permission has been permanently denied. Please enable it in your device settings to use this feature.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                openAppSettings();
              },
              child: const Text('Open Settings'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _pickAudioFile() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['mp3', 'wav', 'aac', 'm4a', 'ogg', 'flac', 'wma', 'aiff'],
        allowMultiple: false,
      );

      if (result != null && result.files.isNotEmpty) {
        setState(() {
          _selectedFileName = result.files.single.name;
          _selectedFilePath = result.files.single.path;
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Audio file selected: $_selectedFileName'),
              backgroundColor: const Color(0xFF1E88A8),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error picking file: ${e.toString()}'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
      print('File picker error: $e');
    }
  }

  void _transcribeAudio() async {
    if (_selectedFilePath == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No audio file selected'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isTranscribing = true;
    });

    try {
      // Step 1: Upload the audio file to AssemblyAI
      final uploadUrl = await _uploadAudioFile(_selectedFilePath!);
      
      if (uploadUrl == null) {
        throw Exception('Failed to upload audio file');
      }

      // Step 2: Submit the transcription request
      final transcriptId = await _submitTranscription(uploadUrl);
      
      if (transcriptId == null) {
        throw Exception('Failed to submit transcription');
      }

      // Step 3: Poll for transcription completion
      final transcriptionData = await _pollTranscription(transcriptId);
      
      if (transcriptionData == null) {
        throw Exception('Failed to get transcription');
      }

      // Step 4: Navigate to transcription screen
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => TranscriptionScreen(
              transcriptionData: transcriptionData,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isTranscribing = false;
        });
      }
    }
  }

  Future<String?> _uploadAudioFile(String filePath) async {
    try {
      final file = File(filePath);
      final bytes = await file.readAsBytes();

      final response = await http.post(
        Uri.parse('https://api.assemblyai.com/v2/upload'),
        headers: {
          'authorization': _assemblyAiApiKey,
        },
        body: bytes,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return data['upload_url'] as String?;
      } else {
        print('Upload failed: ${response.statusCode} - ${response.body}');
        return null;
      }
    } catch (e) {
      print('Upload error: $e');
      return null;
    }
  }

  Future<String?> _submitTranscription(String audioUrl) async {
    try {
      final response = await http.post(
        Uri.parse('https://api.assemblyai.com/v2/transcript'),
        headers: {
          'authorization': _assemblyAiApiKey,
          'Content-Type': 'application/json',
        },
        body: json.encode({
          'audio_url': audioUrl,
          'speaker_labels': true,
        }),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return data['id'] as String?;
      } else {
        print('Transcription submit failed: ${response.statusCode} - ${response.body}');
        return null;
      }
    } catch (e) {
      print('Submit error: $e');
      return null;
    }
  }

  Future<Map<String, dynamic>?> _pollTranscription(String transcriptId) async {
    try {
      // Poll every 3 seconds until transcription is complete
      while (true) {
        await Future.delayed(const Duration(seconds: 3));

        final response = await http.get(
          Uri.parse('https://api.assemblyai.com/v2/transcript/$transcriptId'),
          headers: {
            'authorization': _assemblyAiApiKey,
          },
        );

        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          final status = data['status'] as String?;

          if (status == 'completed') {
            return data;
          } else if (status == 'error') {
            throw Exception('Transcription failed: ${data['error']}');
          }
          // Continue polling if status is 'queued' or 'processing'
        } else {
          print('Poll failed: ${response.statusCode} - ${response.body}');
          return null;
        }
      }
    } catch (e) {
      print('Poll error: $e');
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              const Spacer(),
              
              // Title
              const Text(
                'AI Meeting Assistant',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1E88A8),
                  letterSpacing: 0.5,
                ),
              ),
              
              const Spacer(),
              
              // Microphone Icon
              Container(
                width: 120,
                height: 120,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFF1E88A8),
                ),
                child: const Icon(
                  Icons.mic,
                  size: 60,
                  color: Colors.white,
                ),
              ),
              
              const Spacer(),
              
              // Conditional Button Display
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 40),
                child: _selectedFileName == null
                    ? Row(
                        children: [
                          // Start Recording Button
                          Expanded(
                            child: SizedBox(
                              height: 50,
                              child: ElevatedButton(
                                onPressed: _checkMicrophonePermissionAndRecord,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF1E88A8),
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(25),
                                  ),
                                ),
                                child: const Text(
                                  'Start Recording',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          
                          const SizedBox(width: 16),
                          
                          // Upload Audio Button
                          Expanded(
                            child: SizedBox(
                              height: 50,
                              child: ElevatedButton(
                                onPressed: _pickAudioFile,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFE8F4F8),
                                  foregroundColor: const Color(0xFF1E88A8),
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(25),
                                  ),
                                ),
                                child: const Text(
                                  'Upload Audio',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    : SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton(
                          onPressed: _isTranscribing ? null : _transcribeAudio,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1E88A8),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(25),
                            ),
                            disabledBackgroundColor: const Color(0xFF1E88A8).withOpacity(0.5),
                          ),
                          child: _isTranscribing
                              ? Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: const [
                                    SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                      ),
                                    ),
                                    SizedBox(width: 12),
                                    Text(
                                      'Transcribing...',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                )
                              : const Text(
                                  'Transcribe',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                        ),
                      ),
              ),
              
              // Display selected file name if available
              if (_selectedFileName != null) ...[
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 40),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8E8E8),
                      borderRadius: BorderRadius.circular(25),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.audio_file,
                          color: Color(0xFF333333),
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _selectedFileName!,
                            style: const TextStyle(
                              fontSize: 14,
                              color: Color(0xFF333333),
                              fontWeight: FontWeight.w500,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () {
                            setState(() {
                              _selectedFileName = null;
                              _selectedFilePath = null;
                            });
                          },
                          child: const Icon(
                            Icons.close,
                            size: 20,
                            color: Color(0xFF333333),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              
              const SizedBox(height: 80),
            ],
          ),
        ),
      ),
    );
  }
}