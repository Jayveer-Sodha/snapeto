import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import '../theme/app_theme.dart';
import 'pre_refine_screen.dart';

class CameraScreen extends StatefulWidget {
  /// Optional preset meal type — when the user tapped the `+` icon on a
  /// specific section of the dashboard (e.g. "Snacks"), pass it through so
  /// the PreRefineScreen dropdown lands on the correct option.
  final String? initialMealType;
  const CameraScreen({super.key, this.initialMealType});
  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  CameraController? _controller;
  List<CameraDescription> _cameras = const [];
  int _currentCameraIndex = 0;
  bool _initialising = true;
  bool _capturing = false;
  bool _recognising = false;
  bool _permanentlyDenied = false;
  bool _flashOn = false;
  /// 0 = Barcode (placeholder), 1 = Meal (default), 2 = Label (placeholder).
  /// Only Meal is wired up to the AI recognition pipeline today; the others
  /// flip the segmented bar state so the UI matches the mockup, but tapping
  /// the shutter still uses the Meal flow.
  int _modeIndex = 1;
  String? _capturedPhotoPath;
  // ignore: unused_field
  final String _status = '';
  String? _error;
  late final AnimationController _dotsCtrl;

  // ignore: unused_field
  static const _messages = [
    'Looking at your plate',
    'Identifying dishes',
    'Estimating portions',
    'Reading the spices',
    'Almost there',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _dotsCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    )..repeat();
    _setup();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // User may have just toggled the camera permission in Settings — re-check
    // so we don't keep showing a stale "denied" error.
    if (state == AppLifecycleState.resumed && _controller == null) {
      _setup();
    }
  }

  Future<void> _setup() async {
    if (!mounted) return;
    setState(() {
      _initialising = true;
      _error = null;
      _permanentlyDenied = false;
    });
    try {
      // On iOS, let the camera plugin trigger the native permission dialog
      // directly via availableCameras + CameraController.initialize(). The
      // permission_handler request was silently failing on iOS 26 (toggle
      // never appeared in Settings → Snapeto).
      final cams = await availableCameras();
      if (cams.isEmpty) {
        if (!mounted) return;
        setState(() {
          _initialising = false;
          _error = 'No camera found.';
        });
        return;
      }
      _cameras = cams;
      _currentCameraIndex = cams.indexWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
      );
      if (_currentCameraIndex < 0) _currentCameraIndex = 0;
      final controller = CameraController(
        cams[_currentCameraIndex],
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
    } on CameraException catch (e) {
      if (!mounted) return;
      final denied = e.code == 'CameraAccessDenied' ||
          e.code == 'CameraAccessDeniedWithoutPrompt' ||
          e.code == 'CameraAccessRestricted';
      setState(() {
        _initialising = false;
        _permanentlyDenied = denied;
        _error = denied
            ? 'Camera access is off. Open Settings to enable it.'
            : 'Could not start camera: ${e.description ?? e.code}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _initialising = false;
        _error = 'Could not start camera: $e';
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _dotsCtrl.dispose();
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _toggleFlash() async {
    final c = _controller;
    if (c == null) return;
    try {
      final next = !_flashOn;
      await c.setFlashMode(next ? FlashMode.torch : FlashMode.off);
      if (!mounted) return;
      setState(() => _flashOn = next);
    } catch (_) {}
  }

  Future<void> _flipCamera() async {
    if (_cameras.length < 2 || _controller == null) return;
    final nextIndex = (_currentCameraIndex + 1) % _cameras.length;
    final newController = CameraController(
      _cameras[nextIndex],
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );
    try {
      await _controller!.dispose();
      await newController.initialize();
      if (!mounted) return;
      setState(() {
        _controller = newController;
        _currentCameraIndex = nextIndex;
        _flashOn = false; // flash state doesn't carry across cameras
      });
    } catch (_) {}
  }

  Future<void> _snap() async {
    if (_controller == null || _capturing || _recognising) return;
    setState(() => _capturing = true);
    try {
      final file = await _controller!.takePicture();
      await _recogniseAndNavigate(file.path);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _capturing = false;
        _recognising = false;
        _error = '$e';
      });
    }
  }

  Future<void> _pickFromGallery() async {
    if (_capturing || _recognising) return;
    setState(() => _capturing = true);
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (picked == null) {
        // User dismissed picker — quietly reset and stay on camera.
        if (!mounted) return;
        setState(() => _capturing = false);
        return;
      }
      await _recogniseAndNavigate(picked.path);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _capturing = false;
        _recognising = false;
        _error = '$e';
      });
    }
  }

  Future<void> _recogniseAndNavigate(String sourcePath) async {
    // Save the photo into Documents/photos (stable across launches), then
    // hand off to the PreRefineScreen — the AI runs asynchronously via the
    // RecognitionQueue, so the user gets straight back to logging the next
    // meal instead of waiting on a long generation here.
    final dir = await getApplicationDocumentsDirectory();
    final savedPath = p.join(
      dir.path,
      'photos',
      '${DateTime.now().millisecondsSinceEpoch}.jpg',
    );
    await Directory(p.dirname(savedPath)).create(recursive: true);
    await File(sourcePath).copy(savedPath);

    if (!mounted) return;
    setState(() {
      _capturing = false;
      _capturedPhotoPath = savedPath;
    });

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => PreRefineScreen(
          photoPath: savedPath,
          initialMealType: widget.initialMealType,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_initialising) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: CircularProgressIndicator(color: Colors.white)),
      );
    }
    if (_error != null) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const Spacer(),
                Text(_error!,
                    style: const TextStyle(color: Colors.white, fontSize: 16)),
                const SizedBox(height: 16),
                if (_permanentlyDenied)
                  FilledButton(
                    onPressed: () async {
                      await openAppSettings();
                    },
                    child: const Text('Open Settings'),
                  )
                else
                  FilledButton(
                    onPressed: _setup,
                    child: const Text('Try again'),
                  ),
                const Spacer(),
              ],
            ),
          ),
        ),
      );
    }
    // Full-bleed camera — no SafeArea on top so the camera preview fills the
    // viewport edge-to-edge like the mockup. We pad the controls manually
    // using MediaQuery insets.
    return Scaffold(
      backgroundColor: Colors.black,
      body: _recognising
          ? SafeArea(child: _buildRecognising())
          : _buildCamera(),
    );
  }

  Widget _buildCamera() {
    final insets = MediaQuery.of(context).padding;
    return Stack(
      children: [
        // Full-bleed camera preview (BoxFit.cover to match mockup's filled look)
        Positioned.fill(
          child: ClipRect(
            child: OverflowBox(
              alignment: Alignment.center,
              child: FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: _controller!.value.previewSize?.height ?? 1,
                  height: _controller!.value.previewSize?.width ?? 1,
                  child: CameraPreview(_controller!),
                ),
              ),
            ),
          ),
        ),
        // Edge vignette over the preview
        const Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  radius: 1.0,
                  colors: [Color(0x00000000), Color(0x73000000)],
                  stops: [0.5, 1.0],
                ),
              ),
            ),
          ),
        ),
        // ============ TOP ROW (close · AI-ready pill · flash) ============
        Positioned(
          top: insets.top + 12,
          left: 18,
          right: 18,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _GlassButton(
                onTap: () => Navigator.of(context).pop(),
                child: const Icon(Icons.close, color: Colors.white, size: 18),
              ),
              _AiReadyPill(),
              _GlassButton(
                onTap: _toggleFlash,
                child: Icon(
                  _flashOn ? Icons.flash_on : Icons.flash_off,
                  color: _flashOn ? AppTheme.greenAccent : Colors.white,
                  size: 18,
                ),
              ),
            ],
          ),
        ),
        // ============ FRAME CORNER BRACKETS ============
        Positioned(
          top: insets.top + 80,
          left: 28,
          right: 28,
          bottom: 220,
          child: const IgnorePointer(child: _FrameCorners()),
        ),
        // ============ HINT (Fill the frame…) ============
        const Positioned(
          bottom: 240,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Fill the frame with your meal',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.2,
                    shadows: [
                      Shadow(blurRadius: 8, color: Color(0x73000000)),
                    ],
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Snapeto reads portions automatically',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: Color(0xC7FFFFFF),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    shadows: [
                      Shadow(blurRadius: 6, color: Color(0x73000000)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        // ============ MODE BAR (Barcode | Meal | Label) ============
        Positioned(
          bottom: 200,
          left: 0,
          right: 0,
          child: Center(
            child: _ModeBar(
              index: _modeIndex,
              onChange: (i) {
                setState(() => _modeIndex = i);
                if (i != 1) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content:
                          Text('Barcode and label scanning coming soon.'),
                      duration: Duration(seconds: 2),
                    ),
                  );
                  // Snap back to Meal so the shutter still works.
                  Future.delayed(const Duration(milliseconds: 800), () {
                    if (!mounted) return;
                    setState(() => _modeIndex = 1);
                  });
                }
              },
            ),
          ),
        ),
        // ============ BOTTOM CONTROLS (gallery · shutter · flip) ============
        Positioned(
          bottom: insets.bottom + 32,
          left: 0,
          right: 0,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 14),
                      child: _PhotosTile(
                        onTap: _capturing || _recognising
                            ? () {}
                            : _pickFromGallery,
                      ),
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: _snap,
                  child: AnimatedScale(
                    duration: const Duration(milliseconds: 120),
                    scale: _capturing ? 0.92 : 1.0,
                    child: Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.35),
                          width: 5,
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 14),
                      child: _GlassButton(
                        size: 44,
                        radius: 14,
                        onTap: _flipCamera,
                        child: const Icon(Icons.cameraswitch_outlined,
                            color: Colors.white, size: 22),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRecognising() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      child: Column(
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: _GlassButton(
              child: const Icon(Icons.close, color: Colors.white, size: 18),
              onTap: () => Navigator.of(context).pop(),
            ),
          ),
          const Spacer(),
          if (_capturedPhotoPath != null)
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.green.withValues(alpha: 0.18),
                    blurRadius: 32,
                    spreadRadius: 4,
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Image.file(
                    File(_capturedPhotoPath!),
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
          const SizedBox(height: 36),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 360),
            child: Text(
              _status,
              key: ValueKey(_status),
              style: const TextStyle(
                fontFamily: 'Inter',
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.3,
              ),
            ),
          ),
          const SizedBox(height: 14),
          _Dots(controller: _dotsCtrl),
          const Spacer(),
          Text(
            'Gemma 4 · on your device · no internet',
            style: TextStyle(
              fontFamily: 'Inter',
              color: Colors.white.withValues(alpha: 0.4),
              fontSize: 12,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassButton extends StatelessWidget {
  final Widget child;
  final VoidCallback onTap;
  final double size;
  /// If null, the button is circular. If set, it's a rounded square with this
  /// corner radius (matches the 14px-rounded gallery picker in the mockup).
  final double? radius;
  const _GlassButton({
    required this.child,
    required this.onTap,
    this.size = 40,
    this.radius,
  });
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          shape: radius == null ? BoxShape.circle : BoxShape.rectangle,
          borderRadius:
              radius == null ? null : BorderRadius.circular(radius!),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.22),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.25),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Center(child: child),
      ),
    );
  }
}

class _PhotosTile extends StatelessWidget {
  final VoidCallback onTap;
  const _PhotosTile({required this.onTap});
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.28),
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.30),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: const Center(
                  child: Icon(Icons.photo_library_outlined,
                      color: Colors.white, size: 20),
                ),
              ),
              Positioned(
                right: -4,
                bottom: -4,
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: AppTheme.green,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.18),
                      width: 2,
                    ),
                  ),
                  child: const Icon(Icons.check,
                      color: Colors.white, size: 10),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'PHOTOS',
            style: TextStyle(
              fontFamily: 'Inter',
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }
}

// Top-center "AI ready · point at your plate" pill with green-glow dot.
class _AiReadyPill extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: AppTheme.greenAccent,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppTheme.greenAccent.withValues(alpha: 0.4),
                  blurRadius: 6,
                  spreadRadius: 2,
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          const Text(
            'AI ready · point at your plate',
            style: TextStyle(
              fontFamily: 'Inter',
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.1,
            ),
          ),
        ],
      ),
    );
  }
}

// Four 24×24 L-shaped white corner brackets framing the meal.
class _FrameCorners extends StatelessWidget {
  const _FrameCorners();
  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(top: 0, left: 0, child: _corner(topLeft: true)),
        Positioned(top: 0, right: 0, child: _corner(topRight: true)),
        Positioned(bottom: 0, left: 0, child: _corner(bottomLeft: true)),
        Positioned(bottom: 0, right: 0, child: _corner(bottomRight: true)),
      ],
    );
  }

  Widget _corner({
    bool topLeft = false,
    bool topRight = false,
    bool bottomLeft = false,
    bool bottomRight = false,
  }) {
    const side = BorderSide(color: Colors.white, width: 2);
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        border: Border(
          top: topLeft || topRight ? side : BorderSide.none,
          bottom: bottomLeft || bottomRight ? side : BorderSide.none,
          left: topLeft || bottomLeft ? side : BorderSide.none,
          right: topRight || bottomRight ? side : BorderSide.none,
        ),
        borderRadius: BorderRadius.only(
          topLeft: topLeft ? const Radius.circular(12) : Radius.zero,
          topRight: topRight ? const Radius.circular(12) : Radius.zero,
          bottomLeft: bottomLeft ? const Radius.circular(12) : Radius.zero,
          bottomRight: bottomRight ? const Radius.circular(12) : Radius.zero,
        ),
      ),
    );
  }
}

// Bottom segmented mode bar (Barcode | Meal | Label). Meal is the active mode
// — Barcode/Label are placeholders to match the mockup, not wired up yet.
class _ModeBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onChange;
  const _ModeBar({required this.index, required this.onChange});
  @override
  Widget build(BuildContext context) {
    const labels = ['Barcode', 'Meal', 'Label'];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.40),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < labels.length; i++)
            GestureDetector(
              onTap: () => onChange(i),
              child: _ModeButton(label: labels[i], active: index == i),
            ),
        ],
      ),
    );
  }
}

class _ModeButton extends StatelessWidget {
  final String label;
  final bool active;
  const _ModeButton({required this.label, required this.active});
  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: active ? Colors.white : Colors.transparent,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.1,
          color: active ? AppTheme.ink : Colors.white.withValues(alpha: 0.7),
        ),
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  final AnimationController controller;
  const _Dots({required this.controller});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (_, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final phase = (controller.value - i * 0.18).clamp(0.0, 1.0);
            final pulse = (1.0 - (phase * 2 - 1).abs()).clamp(0.3, 1.0);
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color:
                      Colors.white.withValues(alpha: 0.2 + 0.7 * pulse),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}
