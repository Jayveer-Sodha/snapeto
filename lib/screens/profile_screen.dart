import 'package:flutter/material.dart';
import '../main.dart';
import '../models/profile.dart';
import '../theme/app_theme.dart';
import '../utils/responsive.dart';
import '../widgets/segmented_selector.dart';
import 'settings_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _age = TextEditingController();
  final _weight = TextEditingController();
  final _height = TextEditingController();
  Sex _sex = Sex.male;
  ActivityLevel _activity = ActivityLevel.moderate;
  Goal _goal = Goal.maintain;
  Region _region = Region.pan;
  Diet _diet = Diet.vegetarian;
  Cuisine _cuisine = Cuisine.any;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await services.profile.load();
    if (p == null) {
      setState(() => _loaded = true);
      return;
    }
    _name.text = p.name ?? '';
    _age.text = p.age.toString();
    _weight.text = p.weightKg.toString();
    _height.text = p.heightCm.toString();
    setState(() {
      _sex = p.sex;
      _activity = p.activity;
      _goal = p.goal;
      _region = p.region;
      _diet = p.diet;
      _cuisine = p.cuisine;
      _loaded = true;
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _age.dispose();
    _weight.dispose();
    _height.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final p = Profile(
      name: _name.text.trim().isEmpty ? null : _name.text.trim(),
      age: int.parse(_age.text),
      sex: _sex,
      weightKg: double.parse(_weight.text),
      heightCm: double.parse(_height.text),
      activity: _activity,
      goal: _goal,
      region: _region,
      diet: _diet,
      cuisine: _cuisine,
    );
    await services.profile.save(p);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  String? _intReq(String? v) {
    if (v == null || v.isEmpty) return 'Required';
    if (int.tryParse(v) == null) return 'Numbers only';
    return null;
  }

  String? _doubleReq(String? v) {
    if (v == null || v.isEmpty) return 'Required';
    if (double.tryParse(v) == null) return 'Numbers only';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const Scaffold(
          body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        leading: const BackButton(),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: PageContainer(
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(0, 4, 0, 110),
              children: [
                _SectionLabel('About you'),
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'Name (optional)'),
                ),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    child: TextFormField(
                      controller: _age,
                      decoration: const InputDecoration(labelText: 'Age'),
                      keyboardType: TextInputType.number,
                      validator: _intReq,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SegmentedSelector<Sex>(
                      options: const [
                        (value: Sex.male, label: 'Male'),
                        (value: Sex.female, label: 'Female'),
                        (value: Sex.other, label: 'Other'),
                      ],
                      value: _sex,
                      onChanged: (v) => setState(() => _sex = v),
                    ),
                  ),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    child: TextFormField(
                      controller: _weight,
                      decoration:
                          const InputDecoration(labelText: 'Weight (kg)'),
                      keyboardType: const TextInputType.numberWithOptions(
                          decimal: true),
                      validator: _doubleReq,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      controller: _height,
                      decoration:
                          const InputDecoration(labelText: 'Height (cm)'),
                      keyboardType: const TextInputType.numberWithOptions(
                          decimal: true),
                      validator: _doubleReq,
                    ),
                  ),
                ]),
                const SizedBox(height: 20),
                _SectionLabel('Your cuisine'),
                _DropdownTile<Region>(
                  label: 'Region',
                  value: _region,
                  items: Region.values
                      .map((r) => DropdownMenuItem(value: r, child: Text(r.label)))
                      .toList(),
                  onChanged: (v) => setState(() => _region = v ?? _region),
                ),
                _DropdownTile<Diet>(
                  label: 'Diet',
                  value: _diet,
                  items: Diet.values
                      .map((d) => DropdownMenuItem(value: d, child: Text(d.label)))
                      .toList(),
                  onChanged: (v) => setState(() => _diet = v ?? _diet),
                ),
                _DropdownTile<Cuisine>(
                  label: 'Native cuisine',
                  value: _cuisine,
                  items: Cuisine.values
                      .map((c) =>
                          DropdownMenuItem(value: c, child: Text(c.label)))
                      .toList(),
                  onChanged: (v) => setState(() => _cuisine = v ?? _cuisine),
                ),
                const SizedBox(height: 20),
                _SectionLabel('Goal'),
                _DropdownTile<Goal>(
                  label: 'Goal',
                  value: _goal,
                  items: Goal.values
                      .map((g) =>
                          DropdownMenuItem(value: g, child: Text(g.label)))
                      .toList(),
                  onChanged: (v) => setState(() => _goal = v ?? _goal),
                ),
                _DropdownTile<ActivityLevel>(
                  label: 'Activity',
                  value: _activity,
                  items: ActivityLevel.values
                      .map((a) =>
                          DropdownMenuItem(value: a, child: Text(a.label)))
                      .toList(),
                  onChanged: (v) => setState(() => _activity = v ?? _activity),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.greenSoft,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: _LiveTargetPreview(
                    age: int.tryParse(_age.text),
                    weight: double.tryParse(_weight.text),
                    height: double.tryParse(_height.text),
                    sex: _sex,
                    activity: _activity,
                    goal: _goal,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: FilledButton(
            onPressed: _save,
            child: const Text('Save profile'),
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
      padding: const EdgeInsets.only(bottom: 10, top: 6),
      child: Text(text.toUpperCase(),
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 11,
            letterSpacing: 1.4,
            fontWeight: FontWeight.w700,
            color: Theme.of(context).textTheme.bodyMedium?.color,
          )),
    );
  }
}

class _DropdownTile<T> extends StatelessWidget {
  final String label;
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;
  const _DropdownTile({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Text(label,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: Theme.of(context).colorScheme.onSurface,
                )),
            const Spacer(),
            DropdownButton<T>(
              value: value,
              items: items,
              onChanged: onChanged,
              underline: const SizedBox(),
              isDense: true,
              borderRadius: BorderRadius.circular(12),
            ),
          ],
        ),
      ),
    );
  }
}

class _LiveTargetPreview extends StatelessWidget {
  final int? age;
  final double? weight;
  final double? height;
  final Sex sex;
  final ActivityLevel activity;
  final Goal goal;
  const _LiveTargetPreview({
    required this.age,
    required this.weight,
    required this.height,
    required this.sex,
    required this.activity,
    required this.goal,
  });

  @override
  Widget build(BuildContext context) {
    if (age == null || weight == null || height == null) {
      return Text(
        'Enter age, weight and height to see your daily target.',
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 12,
          color: AppTheme.greenDeep,
        ),
      );
    }
    final p = Profile(
      age: age!,
      sex: sex,
      weightKg: weight!,
      heightCm: height!,
      activity: activity,
      goal: goal,
    );
    final macros = p.dailyMacroTargets;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Your daily target',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.greenDeep.withValues(alpha: 0.7),
                  )),
              const SizedBox(height: 4),
              Text(
                '${p.dailyKcalTarget.toStringAsFixed(0)} kcal',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  color: AppTheme.greenDeep,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'P ${macros.protein.toStringAsFixed(0)}g · '
                'C ${macros.carbs.toStringAsFixed(0)}g · '
                'F ${macros.fat.toStringAsFixed(0)}g',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  color: AppTheme.greenDeep.withValues(alpha: 0.8),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
