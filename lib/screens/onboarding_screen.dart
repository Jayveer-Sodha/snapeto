import 'package:flutter/material.dart';
import '../main.dart';
import '../services/gemma_service.dart';
import 'home_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _tokenCtrl = TextEditingController();
  bool _downloading = false;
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
    if (token.isEmpty) {
      setState(() => _error = 'HuggingFace token required.');
      return;
    }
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
        MaterialPageRoute(builder: (_) => const HomeScreen()),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _error = '$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Padding(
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
              const SizedBox(height: 40),
              Text('One-time setup', style: t.titleLarge),
              const SizedBox(height: 12),
              Text(
                'Snapeto runs Gemma 4 E2B on your device. Download is ~2.4 GB. WiFi recommended.\n\nPaste a HuggingFace read token below. (Required because Gemma is gated by Google. Free at huggingface.co/settings/tokens after accepting the Gemma license.)',
                style: t.bodyMedium,
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _tokenCtrl,
                enabled: !_downloading,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'hf_xxx token',
                  border: OutlineInputBorder(),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
              const Spacer(),
              if (_downloading) ...[
                Text(_status, style: t.bodyMedium),
                const SizedBox(height: 8),
                LinearProgressIndicator(value: _progress > 0 ? _progress : null),
                const SizedBox(height: 24),
              ],
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _downloading ? null : _start,
                  child: Text(
                    _downloading ? 'Downloading…' : 'Download and continue',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
