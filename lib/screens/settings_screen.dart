import 'package:flutter/material.dart';
import '../main.dart';
import '../theme/app_theme.dart';
import '../utils/responsive.dart';
import '../widgets/pulse_plate_logo.dart';
import 'about_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Future<int> _mealCount() async {
    var n = 0;
    final now = DateTime.now();
    for (var i = 0; i < 60; i++) {
      n += (await services.db
              .mealsForDay(now.subtract(Duration(days: i))))
          .length;
    }
    return n;
  }

  Future<void> _resetData() async {
    final confirm = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Reset everything?',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(
                'Clears all logged meals, your profile, chat history, and the demo data flag. The Gemma model stays on device. Cannot be undone.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 22),
              FilledButton(
                style:
                    FilledButton.styleFrom(backgroundColor: AppTheme.danger),
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Reset everything'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Cancel'),
              ),
            ],
          ),
        ),
      ),
    );
    if (confirm != true) return;
    await services.db.wipeAll();
    await services.profile.clear();
    await services.gemma.clearInstalled();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const BootScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings'), leading: const BackButton()),
      body: SafeArea(
        child: PageContainer(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(0, 4, 0, 40),
            children: [
              _SectionLabel('Snapeto'),
              _Row(
                icon: const PulsePlateLogo(size: 24),
                title: 'About Snapeto',
                subtitle: 'Data sources · model · licence · author',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AboutScreen()),
                ),
              ),
              const SizedBox(height: 18),
              _SectionLabel('Model'),
              _Row(
                icon: const Icon(Icons.memory_rounded,
                    color: AppTheme.greenDeep, size: 18),
                title: 'Gemma 4 E2B',
                subtitle: '2.4 GB · installed on device · runs offline',
              ),
              const SizedBox(height: 18),
              _SectionLabel('Data'),
              FutureBuilder<int>(
                future: _mealCount(),
                builder: (_, snap) {
                  final count = snap.data ?? 0;
                  return _Row(
                    icon: const Icon(Icons.history_rounded,
                        color: AppTheme.greenDeep, size: 18),
                    title: 'Meals logged',
                    subtitle: '$count in the last 60 days',
                  );
                },
              ),
              const SizedBox(height: 12),
              _Row(
                icon: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: AppTheme.danger.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.delete_outline_rounded,
                      color: AppTheme.danger, size: 18),
                ),
                noIconWrapper: true,
                title: 'Reset everything',
                titleColor: AppTheme.danger,
                subtitle: 'Clear meals, profile, chats',
                onTap: _resetData,
              ),
              const SizedBox(height: 32),
              Center(
                child: Text(
                  'Snapeto · v1.0 · weekend build',
                  style: t.bodyMedium?.copyWith(fontSize: 11),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 6),
      child: Text(text.toUpperCase(),
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 11,
            letterSpacing: 1.4,
            fontWeight: FontWeight.w700,
            color: AppTheme.muted,
          )),
    );
  }
}

class _Row extends StatelessWidget {
  final Widget icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Color? titleColor;
  final bool noIconWrapper;
  const _Row({
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.titleColor,
    this.noIconWrapper = false,
  });
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: AppTheme.surface2,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              children: [
                if (noIconWrapper)
                  icon
                else
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: AppTheme.greenSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(child: icon),
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: titleColor ?? AppTheme.ink,
                          )),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(subtitle!,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 11,
                              color: AppTheme.muted,
                            )),
                      ],
                    ],
                  ),
                ),
                if (onTap != null)
                  const Icon(Icons.chevron_right_rounded,
                      size: 18, color: AppTheme.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
