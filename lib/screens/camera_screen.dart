import 'dart:io';
import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import '../main.dart';
import 'refine_screen.dart';

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});
  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  CameraController? _controller;
  bool _initialising = true;
  bool _capturing = false;
  bool _recognising = false;
  String _status = '';
  String? _error;

  @override
  void initState() {
    super.initState();
    _setup();
  }

  Future<void> _setup() async {
    final status = await Permission.camera.request();
    if (!status.isGranted) {
      if (!mounted) return;
      setState(() {
        _initialising = false;
        _error = 'Camera permission denied.';
      });
      return;
    }
    final cams = await availableCameras();
    if (cams.isEmpty) {
      if (!mounted) return;
      setState(() {
        _initialising = false;
        _error = 'No camera found.';
      });
      return;
    }
    final back = cams.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.back,
      orElse: () => cams.first,
    );
    final controller = CameraController(
      back,
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );
    await controller.initialize();
    if (!mounted) return;
    setState(() {
      _controller = controller;
      _initialising = false;
    });
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _snap() async {
    if (_controller == null || _capturing || _recognising) return;
    setState(() {
      _capturing = true;
      _status = 'Capturing…';
    });
    try {
      final file = await _controller!.takePicture();
      setState(() {
        _capturing = false;
        _recognising = true;
        _status = 'Recognising… first run loads the model.';
      });
      final dir = await getApplicationDocumentsDirectory();
      final savedPath = p.join(
        dir.path,
        'photos',
        '${DateTime.now().millisecondsSinceEpoch}.jpg',
      );
      await Directory(p.dirname(savedPath)).create(recursive: true);
      await File(file.path).copy(savedPath);

      final raw = await File(savedPath).readAsBytes();
      final decoded = img.decodeImage(raw);
      final resized = decoded == null
          ? raw
          : Uint8List.fromList(
              img.encodeJpg(
                img.copyResize(decoded, width: 768),
                quality: 80,
              ),
            );

      final result = await services.gemma.recognise(resized);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => RefineScreen(
            photoPath: savedPath,
            recognition: result,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _capturing = false;
        _recognising = false;
        _error = '$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: _initialising
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(_error!,
                          style: t.bodyLarge?.copyWith(color: Colors.white)),
                    ),
                  )
                : Stack(
                    children: [
                      Positioned.fill(child: CameraPreview(_controller!)),
                      Positioned(
                        top: 16,
                        left: 16,
                        child: IconButton(
                          icon: const Icon(Icons.close, color: Colors.white),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ),
                      if (_recognising)
                        Container(
                          color: Colors.black.withValues(alpha: 0.55),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const CircularProgressIndicator(
                                    color: Colors.white),
                                const SizedBox(height: 16),
                                Text(_status,
                                    style: t.bodyLarge
                                        ?.copyWith(color: Colors.white)),
                              ],
                            ),
                          ),
                        ),
                      Positioned(
                        bottom: 32,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: GestureDetector(
                            onTap: _snap,
                            child: Container(
                              width: 76,
                              height: 76,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.5),
                                  width: 4,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }
}
