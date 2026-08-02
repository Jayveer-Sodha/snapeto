import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/app_theme.dart';
import '../utils/responsive.dart';
import '../widgets/pulse_plate_logo.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  Future<void> _open(String url) async {
    final u = Uri.parse(url);
    await launchUrl(u, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(leading: const BackButton(), title: const Text('About')),
      body: SafeArea(
        child: PageContainer(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(0, 4, 0, 40),
            children: [
              const SizedBox(height: 8),
              Center(
                child: Column(
                  children: [
                    const PulsePlateLogo(size: 84),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppTheme.greenSoft,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        'v1.0 · weekend build',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.greenDeep,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text('Snapeto',
                        style: t.displayLarge?.copyWith(fontSize: 42)),
                    const SizedBox(height: 6),
                    Text(
                      'Snap your meal. See your macros.\n100% offline. Free forever.',
                      textAlign: TextAlign.center,
                      style: t.bodyMedium?.copyWith(fontSize: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              _Section(
                title: 'Nutrition data',
                body:
                    'Sourced from the Indian Nutrient Databank (INDB), an open-access database of 1,014 Indian recipes by Jaacks LM et al., 2024 — built on ICMR-NIN\'s Indian Food Composition Tables 2017.',
                linkLabel: 'Paper · DOI 10.1016/j.cdnut.2024.103789',
                onLink: () =>
                    _open('https://doi.org/10.1016/j.cdnut.2024.103789'),
              ),
              _Section(
                title: 'AI model',
                body:
                    'On-device inference via Gemma 4 E2B (Google · Apache 2.0) through the LiteRT-LM runtime. Nothing about your meals leaves your phone.',
                linkLabel: 'Model card on HuggingFace',
                onLink: () => _open(
                    'https://huggingface.co/litert-community/gemma-4-E2B-it-litert-lm'),
              ),
              _Section(
                title: 'Licence',
                body:
                    'Source available under PolyForm Noncommercial 1.0.0. Free to use, study, modify and share — not for resale or hosted commercial use.',
                linkLabel: 'Source code on GitHub',
                onLink: () =>
                    _open('https://github.com/Jayveer-Sodha/snapeto'),
              ),
              _Section(
                title: 'Built in a weekend',
                body:
                    'Part of a series — every weekend, one shipped thing. Follow along on LinkedIn.',
                linkLabel: '@Jayveer-Sodha',
                onLink: () =>
                    _open('https://www.linkedin.com/in/jayveersodha/'),
                highlight: true,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final String body;
  final String? linkLabel;
  final VoidCallback? onLink;
  final bool highlight;
  const _Section({
    required this.title,
    required this.body,
    this.linkLabel,
    this.onLink,
    this.highlight = false,
  });
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: highlight ? AppTheme.greenSoft : AppTheme.surface2,
        borderRadius: BorderRadius.circular(AppTheme.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: highlight ? AppTheme.greenDeep : AppTheme.ink,
              )),
          const SizedBox(height: 6),
          Text(body,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                height: 1.55,
                color: highlight
                    ? AppTheme.greenDeep.withValues(alpha: 0.85)
                    : AppTheme.muted,
              )),
          if (linkLabel != null) ...[
            const SizedBox(height: 8),
            GestureDetector(
              onTap: onLink,
              child: Text(
                '$linkLabel →',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.greenDeep,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
