import 'package:flutter/material.dart';
import '../main.dart';
import '../models/profile.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _age = TextEditingController();
  final _weight = TextEditingController();
  final _height = TextEditingController();
  Sex _sex = Sex.male;
  ActivityLevel _activity = ActivityLevel.moderate;
  Goal _goal = Goal.maintain;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await services.profile.load();
    if (p == null) return;
    setState(() {
      _age.text = p.age.toString();
      _weight.text = p.weightKg.toString();
      _height.text = p.heightCm.toString();
      _sex = p.sex;
      _activity = p.activity;
      _goal = p.goal;
    });
  }

  @override
  void dispose() {
    _age.dispose();
    _weight.dispose();
    _height.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final p = Profile(
      age: int.parse(_age.text),
      sex: _sex,
      weightKg: double.parse(_weight.text),
      heightCm: double.parse(_height.text),
      activity: _activity,
      goal: _goal,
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
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
          children: [
            Text('About you',
                style: t.titleLarge?.copyWith(fontSize: 14, color: Theme.of(context).hintColor)),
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
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<Sex>(
                  initialValue: _sex,
                  decoration: const InputDecoration(labelText: 'Sex'),
                  items: Sex.values
                      .map((s) =>
                          DropdownMenuItem(value: s, child: Text(s.name)))
                      .toList(),
                  onChanged: (v) => setState(() => _sex = v ?? _sex),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: TextFormField(
                  controller: _weight,
                  decoration: const InputDecoration(labelText: 'Weight (kg)'),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  validator: _doubleReq,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _height,
                  decoration: const InputDecoration(labelText: 'Height (cm)'),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  validator: _doubleReq,
                ),
              ),
            ]),
            const SizedBox(height: 24),
            Text('Activity',
                style: t.titleLarge?.copyWith(fontSize: 14, color: Theme.of(context).hintColor)),
            const SizedBox(height: 8),
            DropdownButtonFormField<ActivityLevel>(
              initialValue: _activity,
              items: ActivityLevel.values
                  .map((a) => DropdownMenuItem(value: a, child: Text(a.name)))
                  .toList(),
              onChanged: (v) => setState(() => _activity = v ?? _activity),
            ),
            const SizedBox(height: 24),
            Text('Goal',
                style: t.titleLarge?.copyWith(fontSize: 14, color: Theme.of(context).hintColor)),
            const SizedBox(height: 8),
            DropdownButtonFormField<Goal>(
              initialValue: _goal,
              items: Goal.values
                  .map((g) => DropdownMenuItem(value: g, child: Text(g.name)))
                  .toList(),
              onChanged: (v) => setState(() => _goal = v ?? _goal),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: FilledButton(
            onPressed: _save,
            child: const Text('Save profile'),
          ),
        ),
      ),
    );
  }
}
