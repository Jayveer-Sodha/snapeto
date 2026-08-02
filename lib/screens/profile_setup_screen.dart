import 'package:flutter/material.dart';
import '../main.dart';
import '../models/profile.dart';
import '../theme/app_theme.dart';
import '../utils/responsive.dart';
import '../widgets/pulse_plate_logo.dart';
import '../widgets/segmented_selector.dart';
import 'root_shell.dart';

/// First-launch profile setup — a 3-step wizard. Runs after the model
/// download completes if no profile is saved yet.
class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({super.key});
  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  final _pageCtrl = PageController();
  int _page = 0;

  // Step 1
  final _name = TextEditingController();
  final _age = TextEditingController();

  // Step 2
  final _weight = TextEditingController();
  final _height = TextEditingController();
  Sex _sex = Sex.male;

  // Step 3
  Goal _goal = Goal.maintain;
  ActivityLevel _activity = ActivityLevel.moderate;

  @override
  void dispose() {
    _pageCtrl.dispose();
    _name.dispose();
    _age.dispose();
    _weight.dispose();
    _height.dispose();
    super.dispose();
  }

  // All fields are optional — Continue is always enabled. Missing values
  // get sensible defaults at save time. Users can refine in Profile later.
  bool get _canContinue => true;

  void _next() {
    if (_page < 2) {
      _pageCtrl.animateToPage(
        _page + 1,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    } else {
      _finish();
    }
  }

  Future<void> _finish() async {
    final p = Profile(
      name: _name.text.trim().isEmpty ? null : _name.text.trim(),
      age: int.tryParse(_age.text) ?? 30,
      sex: _sex,
      weightKg: double.tryParse(_weight.text) ?? 70,
      heightCm: double.tryParse(_height.text) ?? 170,
      activity: _activity,
      goal: _goal,
    );
    await services.profile.save(p);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const RootShell()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _Header(page: _page, onBack: _page > 0 ? () {
              _pageCtrl.previousPage(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
              );
            } : null),
            Expanded(
              child: PageView(
                controller: _pageCtrl,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (i) => setState(() => _page = i),
                children: [
                  _StepBasics(name: _name, age: _age),
                  _StepBody(
                    weight: _weight,
                    height: _height,
                    sex: _sex,
                    onSex: (s) => setState(() => _sex = s),
                  ),
                  _StepGoal(
                    goal: _goal,
                    activity: _activity,
                    onGoal: (g) => setState(() => _goal = g),
                    onActivity: (a) => setState(() => _activity = a),
                  ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: FilledButton(
                  onPressed: _canContinue ? _next : null,
                  child: Text(_page < 2 ? 'Continue' : 'Start tracking'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final int page;
  final VoidCallback? onBack;
  const _Header({required this.page, this.onBack});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Row(
        children: [
          AnimatedOpacity(
            duration: const Duration(milliseconds: 150),
            opacity: onBack == null ? 0.0 : 1.0,
            child: GestureDetector(
              onTap: onBack,
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppTheme.surface2,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.arrow_back_rounded, size: 18),
              ),
            ),
          ),
          const Spacer(),
          Row(
            children: List.generate(3, (i) {
              final active = i == page;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 240),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: active ? 22 : 8,
                height: 8,
                decoration: BoxDecoration(
                  color: i <= page ? AppTheme.green : AppTheme.line,
                  borderRadius: BorderRadius.circular(99),
                ),
              );
            }),
          ),
          const Spacer(),
          const SizedBox(width: 36),
        ],
      ),
    );
  }
}

class _StepBasics extends StatelessWidget {
  final TextEditingController name;
  final TextEditingController age;
  const _StepBasics({required this.name, required this.age});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return PageContainer(
      child: ListView(
        padding: const EdgeInsets.only(top: 40, bottom: 40),
        children: [
          const Center(child: PulsePlateLogo(size: 64)),
          const SizedBox(height: 28),
          Text('Welcome', style: t.bodyMedium?.copyWith(fontSize: 13)),
          const SizedBox(height: 4),
          Text("Let's set up your profile",
              style: t.displayMedium?.copyWith(fontSize: 30)),
          const SizedBox(height: 8),
          Text(
            'Snapeto uses this to estimate your daily targets and personalise food suggestions. None of it leaves your phone.',
            style: t.bodyMedium,
          ),
          const SizedBox(height: 32),
          TextField(
            controller: name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Your name (optional)',
            ),
            onChanged: (_) {
              // Trigger rebuild of continue button via FocusScope; we just want to update can-continue.
            },
          ),
          const SizedBox(height: 12),
          StatefulBuilder(builder: (context, setSt) {
            return TextField(
              controller: age,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Age (years)'),
              onChanged: (_) => setSt(() {}),
            );
          }),
        ],
      ),
    );
  }
}

class _StepBody extends StatefulWidget {
  final TextEditingController weight;
  final TextEditingController height;
  final Sex sex;
  final ValueChanged<Sex> onSex;
  const _StepBody({
    required this.weight,
    required this.height,
    required this.sex,
    required this.onSex,
  });
  @override
  State<_StepBody> createState() => _StepBodyState();
}

class _StepBodyState extends State<_StepBody> {
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return PageContainer(
      child: ListView(
        padding: const EdgeInsets.only(top: 40, bottom: 40),
        children: [
          Text('Step 2', style: t.bodyMedium?.copyWith(fontSize: 13)),
          const SizedBox(height: 4),
          Text('A few body details',
              style: t.displayMedium?.copyWith(fontSize: 30)),
          const SizedBox(height: 8),
          Text(
            'Used to estimate your basal metabolic rate (BMR) — the calories you need at rest.',
            style: t.bodyMedium,
          ),
          const SizedBox(height: 32),
          Row(children: [
            Expanded(
              child: TextField(
                controller: widget.weight,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Weight (kg)'),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: widget.height,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Height (cm)'),
                onChanged: (_) => setState(() {}),
              ),
            ),
          ]),
          const SizedBox(height: 20),
          Text('Sex',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 11,
                letterSpacing: 1.4,
                fontWeight: FontWeight.w700,
                color: AppTheme.muted,
              )),
          const SizedBox(height: 8),
          SegmentedSelector<Sex>(
            options: const [
              (value: Sex.male, label: 'Male'),
              (value: Sex.female, label: 'Female'),
              (value: Sex.other, label: 'Other'),
            ],
            value: widget.sex,
            onChanged: widget.onSex,
          ),
        ],
      ),
    );
  }
}

class _StepGoal extends StatelessWidget {
  final Goal goal;
  final ActivityLevel activity;
  final ValueChanged<Goal> onGoal;
  final ValueChanged<ActivityLevel> onActivity;
  const _StepGoal({
    required this.goal,
    required this.activity,
    required this.onGoal,
    required this.onActivity,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return PageContainer(
      child: ListView(
        padding: const EdgeInsets.only(top: 40, bottom: 40),
        children: [
          Text('Step 3', style: t.bodyMedium?.copyWith(fontSize: 13)),
          const SizedBox(height: 4),
          Text("What's your goal?",
              style: t.displayMedium?.copyWith(fontSize: 30)),
          const SizedBox(height: 24),
          _GoalCard(
            icon: Icons.trending_down_rounded,
            label: 'Lose weight',
            sub: 'Aim for ~0.5 kg / week · -500 kcal/day',
            selected: goal == Goal.lose,
            onTap: () => onGoal(Goal.lose),
          ),
          _GoalCard(
            icon: Icons.show_chart_rounded,
            label: 'Maintain',
            sub: 'Just track what you eat',
            selected: goal == Goal.maintain,
            onTap: () => onGoal(Goal.maintain),
          ),
          _GoalCard(
            icon: Icons.trending_up_rounded,
            label: 'Gain weight',
            sub: 'Build muscle · +350 kcal/day',
            selected: goal == Goal.gain,
            onTap: () => onGoal(Goal.gain),
          ),
          const SizedBox(height: 22),
          Text('Activity level',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 11,
                letterSpacing: 1.4,
                fontWeight: FontWeight.w700,
                color: AppTheme.muted,
              )),
          const SizedBox(height: 8),
          SegmentedSelector<ActivityLevel>(
            dense: true,
            options: const [
              (value: ActivityLevel.sedentary, label: 'Sedentary'),
              (value: ActivityLevel.light, label: 'Light'),
              (value: ActivityLevel.moderate, label: 'Moderate'),
              (value: ActivityLevel.active, label: 'Active'),
            ],
            value: activity == ActivityLevel.veryActive
                ? ActivityLevel.active
                : activity,
            onChanged: onActivity,
          ),
        ],
      ),
    );
  }
}

class _GoalCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String sub;
  final bool selected;
  final VoidCallback onTap;
  const _GoalCard({
    required this.icon,
    required this.label,
    required this.sub,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: selected ? AppTheme.greenSoft : AppTheme.surface2,
            borderRadius: BorderRadius.circular(AppTheme.rCard),
            border: Border.all(
              color: selected ? AppTheme.green : Colors.transparent,
              width: 2,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: selected ? AppTheme.green : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon,
                    color: selected ? Colors.white : AppTheme.greenDeep,
                    size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: selected ? AppTheme.greenDeep : AppTheme.ink,
                        )),
                    const SizedBox(height: 2),
                    Text(sub,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          color: selected
                              ? AppTheme.greenDeep.withValues(alpha: 0.75)
                              : AppTheme.muted,
                        )),
                  ],
                ),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: selected ? AppTheme.green : Colors.transparent,
                  border: Border.all(
                    color: selected ? AppTheme.green : AppTheme.line,
                    width: 2,
                  ),
                  shape: BoxShape.circle,
                ),
                child: selected
                    ? const Icon(Icons.check, size: 14, color: Colors.white)
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
