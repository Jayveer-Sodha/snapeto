import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../main.dart';
import '../services/gemma_service.dart';
import 'profile_setup_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static final _tokenPage = Uri.parse('https://huggingface.co/settings/tokens');
  static final _signupPage = Uri.parse('https://huggingface.co/join');

  final _tokenCtrl = TextEditingController();
  bool _downloading = false;
  bool _showTokenField = false;
  double _progress = 0;
  String _status = '';
  String? _error;

  @override
  void dispose() {
    _tokenCtrl.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final token = _tokenCtrl.text.trim();
    setState(() {
      _error = null;
      _downloading = true;
      _progress = 0;
      _status = 'Connecting…';
    });
    try {
      await services.gemma.saveHfToken(token);
      await services.gemma.install(
        GemmaModelChoice.e2b,
        (p) {
          if (!mounted) return;
          setState(() {
            _progress = p.percent;
            _status = p.status;
          });
        },
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const ProfileSetupScreen()),
      );
    } catch (e) {
      if (!mounted) return;
      final msg = '$e';
      final needsToken = msg.contains('401') ||
          msg.contains('403') ||
          msg.toLowerCase().contains('unauthor');
      setState(() {
        _downloading = false;
        _error = needsToken
            ? 'Download blocked — HuggingFace needs a token. Tap "Get a token" below.'
            : msg;
        if (needsToken) _showTokenField = true;
      });
    }
  }

  Future<void> _openUrl(Uri u) async {
    if (!await launchUrl(u, mode: LaunchMode.externalApplication)) {
      if (!mounted) return;
      setState(() => _error = 'Could not open browser. URL: $u');
    }
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text == null || text.isEmpty) return;
    _tokenCtrl.text = text;
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Snapeto', style: t.displayMedium),
              const SizedBox(height: 8),
              Text(
                'Offline food tracker for Indian cuisine.',
                style: t.bodyMedium,
              ),
              const SizedBox(height: 48),
              Text('One-time setup', style: t.titleLarge),
              const SizedBox(height: 12),
              Text(
                'Snapeto runs Gemma 4 E2B on your device. The model is ~2.4 GB. Use WiFi.\n\nDownload tries anonymously first. If HuggingFace rate-limits you, you can add a free token below.',
                style: t.bodyMedium,
              ),
              const SizedBox(height: 28),
              if (!_showTokenField)
                TextButton.icon(
                  onPressed: _downloading
                      ? null
                      : () => setState(() => _showTokenField = true),
                  icon: const Icon(Icons.key_outlined, size: 18),
                  label: const Text('I have / need a HuggingFace token'),
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    alignment: Alignment.centerLeft,
                  ),
                ),
              if (_showTokenField) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: cs.onSurface.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'HuggingFace token',
                              style: t.titleLarge?.copyWith(fontSize: 14),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, size: 18),
                            visualDensity: VisualDensity.compact,
                            onPressed: _downloading
                                ? null
                                : () => setState(() => _showTokenField = false),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '3 quick steps:\n  1.  Tap "Get a token" — opens HuggingFace in your browser.\n  2.  Sign in (or sign up if first time), pick "Read", give any name, create.\n  3.  Copy the hf_… string, come back here, tap Paste.',
                        style: t.bodyMedium?.copyWith(fontSize: 12, height: 1.5),
                      ),
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _downloading
                                ? null
                                : () => _openUrl(_tokenPage),
                            icon:
                                const Icon(Icons.open_in_new_rounded, size: 16),
                            label: const Text('Get a token'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed:
                                _downloading ? null : () => _openUrl(_signupPage),
                            icon: const Icon(Icons.person_add_alt_1_outlined,
                                size: 16),
                            label: const Text('Sign up'),
                          ),
                        ),
                      ]),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _tokenCtrl,
                        enabled: !_downloading,
                        obscureText: true,
                        decoration: InputDecoration(
                          labelText: 'hf_xxx token',
                          isDense: true,
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.content_paste_rounded,
                                size: 18),
                            tooltip: 'Paste',
                            onPressed:
                                _downloading ? null : _pasteFromClipboard,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: cs.error.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(_error!,
                      style: t.bodyMedium?.copyWith(color: cs.error)),
                ),
              ],
              const SizedBox(height: 32),
              if (_downloading) ...[
                Text(_status, style: t.bodyMedium),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: _progress > 0 ? _progress : null,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(99),
                ),
                const SizedBox(height: 24),
              ],
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _downloading ? null : _start,
                  child: Text(
                    _downloading ? 'Downloading…' : 'Download model and continue',
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Skip this once — model stays on your device forever after.',
                style: t.bodyMedium?.copyWith(
                  fontSize: 11,
                  color: cs.onSurface.withValues(alpha: 0.5),
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
