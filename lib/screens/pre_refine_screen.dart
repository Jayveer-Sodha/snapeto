import 'dart:io';
import 'package:flutter/material.dart';

import '../main.dart';
import '../models/meal.dart';
import '../services/recognition_queue.dart';
import '../theme/app_theme.dart';

/// Shown immediately after the camera captures a photo. The user supplies
/// portion / cooking-method hints which the queue forwards to Gemma — far
/// more reliable than letting the model guess these from pixels.
class PreRefineScreen extends StatefulWidget {
  final String photoPath;
  /// Optional preset meal type (e.g. "Snacks") — when the user tapped the
  /// `+` icon on a specific dashboard section, the dropdown defaults here
  /// instead of guessing by time-of-day.
  final String? initialMealType;
  const PreRefineScreen({
    super.key,
    required this.photoPath,
    this.initialMealType,
  });

  @override
  State<PreRefineScreen> createState() => _PreRefineScreenState();
}

class _PreRefineScreenState extends State<PreRefineScreen> {
  PortionSize _portion = PortionSize.medium;
  Preparation _prep = Preparation.home;
  OilLevel _oil = OilLevel.normal;
  bool _ghee = false;
  late String _mealType;
  bool _customSelected = false;
  final _customCtrl = TextEditingController();
  /// Optional user-typed dish hint sent to Gemma as ground truth. e.g. "paneer
  /// butter masala with two rotis" — vastly improves recognition accuracy.
  final _dishHintCtrl = TextEditingController();

  static const Map<String, String> _mealEmoji = {
    'Breakfast': '🌅',
    'Lunch': '🍱',
    'Snacks': '🥨',
    'Dinner': '🌙',
  };

  @override
  void initState() {
    super.initState();
    // If the user tapped `+` on a specific section (e.g. Snacks), honour
    // that. Otherwise auto-pick by time of day.
    final preset = widget.initialMealType;
    if (preset != null && kMealTypeLabels.values.contains(preset)) {
      _mealType = preset;
    } else if (preset != null && preset.isNotEmpty) {
      // Custom section label — preserve as custom.
      _customSelected = true;
      _customCtrl.text = preset;
      _mealType = 'Lunch';
    } else {
      _mealType =
          kMealTypeLabels[mealTypeForHour(DateTime.now().hour)] ?? 'Lunch';
    }
  }

  @override
  void dispose() {
    _customCtrl.dispose();
    _dishHintCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final resolvedType = _customSelected
        ? (_customCtrl.text.trim().isEmpty ? 'Custom' : _customCtrl.text.trim())
        : _mealType;
    final dishHint = _dishHintCtrl.text.trim();
    services.queue.submit(
      photoPath: widget.photoPath,
      hints: RecognitionHints(
        portion: _portion,
        preparation: _prep,
        oilLevel: _oil,
        hasGhee: _ghee,
        mealType: resolvedType,
        dishHint: dishHint.isEmpty ? null : dishHint,
      ),
    );
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top;
    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: Stack(
        children: [
          ListView(
            padding: EdgeInsets.fromLTRB(0, topPad + 56, 0, 120),
            children: [
              _buildPhoto(),
              _buildPanel(),
            ],
          ),
          Positioned(
            top: topPad + 8,
            left: 0,
            right: 0,
            child: SizedBox(
              height: 48,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 16),
                      child: Material(
                        color: AppTheme.surface2,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => Navigator.of(context).pop(),
                          child: const SizedBox(
                            width: 40,
                            height: 40,
                            child: Icon(Icons.chevron_left_rounded,
                                color: AppTheme.ink),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const Text(
                    'Tell us about it',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.ink,
                      letterSpacing: -0.3,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: MediaQuery.of(context).padding.bottom + 12,
            child: SizedBox(
              height: 56,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.green,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28),
                  ),
                ),
                onPressed: _submit,
                child: const Text(
                  'Continue · AI will check',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhoto() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppTheme.rCard),
        child: AspectRatio(
          aspectRatio: 16 / 10,
          child: Image.file(File(widget.photoPath), fit: BoxFit.cover),
        ),
      ),
    );
  }

  Widget _buildPanel() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _dishHintField(),
          const SizedBox(height: 18),
          _sectionLabel('PORTION'),
          const SizedBox(height: 8),
          _portionGrid(),
          const SizedBox(height: 18),
          _sectionLabel('OIL'),
          const SizedBox(height: 8),
          _oilGrid(),
          const SizedBox(height: 18),
          _sectionLabel('MADE AT'),
          const SizedBox(height: 8),
          _madeAtGrid(),
          const SizedBox(height: 12),
          _gheeChip(),
          const SizedBox(height: 18),
          _sectionLabel('MEAL TYPE'),
          const SizedBox(height: 8),
          InkWell(
            onTap: _openTypeSheet,
            borderRadius: BorderRadius.circular(AppTheme.rField),
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(AppTheme.rField),
                border: Border.all(color: AppTheme.line),
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppTheme.greenSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _customSelected
                          ? '＋'
                          : (_mealEmoji[_mealType] ?? '🍽️'),
                      style: const TextStyle(fontSize: 18),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _customSelected
                          ? (_customCtrl.text.trim().isEmpty
                              ? 'Custom'
                              : _customCtrl.text.trim())
                          : _mealType,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.ink,
                      ),
                    ),
                  ),
                  const Icon(Icons.keyboard_arrow_down_rounded,
                      color: AppTheme.muted, size: 22),
                ],
              ),
            ),
          ),
          if (_customSelected) ...[
            const SizedBox(height: 10),
            TextField(
              controller: _customCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Name this meal (e.g. Pre-workout)',
              ),
              maxLength: 32,
              buildCounter: (_,
                      {required currentLength,
                      required isFocused,
                      maxLength}) =>
                  null,
              onChanged: (_) => setState(() {}),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontFamily: 'Inter',
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        color: AppTheme.muted,
        letterSpacing: 0.69,
      ),
    );
  }

  Widget _portionGrid() {
    const opts = [
      (
        value: PortionSize.small,
        label: 'Small',
        sub: '~150 g',
        bowls: 1,
      ),
      (
        value: PortionSize.medium,
        label: 'Medium',
        sub: '~300 g',
        bowls: 2,
      ),
      (
        value: PortionSize.large,
        label: 'Large',
        sub: '~450 g',
        bowls: 3,
      ),
      (
        value: PortionSize.extraLarge,
        label: 'XL',
        sub: '~600 g',
        bowls: 4,
      ),
    ];
    return Row(
      children: [
        for (var i = 0; i < opts.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: _OptionTile(
              selected: _portion == opts[i].value,
              onTap: () => setState(() => _portion = opts[i].value),
              icon: _BowlStack(count: opts[i].bowls),
              label: opts[i].label,
              sub: opts[i].sub,
            ),
          ),
        ],
      ],
    );
  }

  Widget _oilGrid() {
    const opts = [
      (value: OilLevel.none, label: 'None', sub: 'oil-free', drops: 0),
      (value: OilLevel.light, label: 'Light', sub: 'a touch', drops: 1),
      (value: OilLevel.normal, label: 'Normal', sub: 'typical', drops: 2),
      (value: OilLevel.oily, label: 'Oily', sub: 'pooling', drops: 3),
    ];
    return Row(
      children: [
        for (var i = 0; i < opts.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: _OptionTile(
              selected: _oil == opts[i].value,
              onTap: () => setState(() => _oil = opts[i].value),
              icon: opts[i].drops == 0
                  ? const Icon(Icons.block,
                      color: AppTheme.muted, size: 18)
                  : _DropRow(count: opts[i].drops),
              label: opts[i].label,
              sub: opts[i].sub,
              compact: true,
            ),
          ),
        ],
      ],
    );
  }

  Widget _dishHintField() {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.rField),
        border: Border.all(color: AppTheme.line),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          const Icon(Icons.edit_note, size: 22, color: AppTheme.muted),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _dishHintCtrl,
              decoration: const InputDecoration(
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                hintText: "What's in it? (optional)",
                contentPadding: EdgeInsets.symmetric(vertical: 14),
              ),
              textInputAction: TextInputAction.done,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: AppTheme.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _madeAtGrid() {
    return Row(
      children: [
        Expanded(
          child: _OptionTile(
            selected: _prep == Preparation.home,
            onTap: () => setState(() => _prep = Preparation.home),
            icon: const Text('🏠', style: TextStyle(fontSize: 22)),
            label: 'Home',
            sub: 'home-cooked',
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _OptionTile(
            selected: _prep == Preparation.restaurant,
            onTap: () => setState(() => _prep = Preparation.restaurant),
            icon: const Text('🍽️', style: TextStyle(fontSize: 22)),
            label: 'Restaurant',
            sub: 'ordered out',
          ),
        ),
      ],
    );
  }

  Widget _gheeChip() {
    return InkWell(
      onTap: () => setState(() => _ghee = !_ghee),
      borderRadius: BorderRadius.circular(AppTheme.rField),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
        decoration: BoxDecoration(
          color: _ghee ? AppTheme.greenSoft : AppTheme.surface,
          borderRadius: BorderRadius.circular(AppTheme.rField),
          border: Border.all(
            color: _ghee ? AppTheme.green : AppTheme.line,
            width: _ghee ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            const Text('✨', style: TextStyle(fontSize: 18)),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Cooked with ghee',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.ink,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Adds ~30–50% kcal vs oil',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11.5,
                      color: AppTheme.muted,
                    ),
                  ),
                ],
              ),
            ),
            Switch(
              value: _ghee,
              onChanged: (v) => setState(() => _ghee = v),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openTypeSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: AppTheme.line,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                for (final e in _mealEmoji.entries)
                  _SheetOption(
                    emoji: e.value,
                    label: e.key,
                    selected: !_customSelected && _mealType == e.key,
                    onTap: () {
                      setState(() {
                        _customSelected = false;
                        _mealType = e.key;
                      });
                      Navigator.of(context).pop();
                    },
                  ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Divider(height: 1),
                ),
                _SheetOption(
                  emoji: '＋',
                  label: 'Custom…',
                  selected: _customSelected,
                  isAccent: true,
                  onTap: () {
                    setState(() => _customSelected = true);
                    Navigator.of(context).pop();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SheetOption extends StatelessWidget {
  final String emoji;
  final String label;
  final bool selected;
  final bool isAccent;
  final VoidCallback onTap;
  const _SheetOption({
    required this.emoji,
    required this.label,
    required this.selected,
    this.isAccent = false,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final fg = isAccent ? AppTheme.green : AppTheme.ink;
    final bg = selected
        ? (isAccent
            ? AppTheme.green.withValues(alpha: 0.08)
            : AppTheme.greenSoft)
        : Colors.transparent;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isAccent
                    ? AppTheme.green.withValues(alpha: 0.12)
                    : AppTheme.greenSoft,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(emoji,
                  style: TextStyle(
                      fontSize: isAccent ? 16 : 17,
                      color: isAccent ? AppTheme.green : null)),
            ),
            const SizedBox(width: 14),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 16,
                fontWeight: isAccent ? FontWeight.w700 : FontWeight.w600,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  final bool selected;
  final VoidCallback onTap;
  final Widget icon;
  final String label;
  final String sub;
  /// Tighter padding + smaller label, used for 4-up rows where each tile is
  /// narrower than the typical 3-up grid.
  final bool compact;
  const _OptionTile({
    required this.selected,
    required this.onTap,
    required this.icon,
    required this.label,
    required this.sub,
    this.compact = false,
  });
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: compact
            ? const EdgeInsets.fromLTRB(6, 10, 6, 10)
            : const EdgeInsets.fromLTRB(12, 14, 12, 12),
        decoration: BoxDecoration(
          color: selected ? AppTheme.greenSoft : AppTheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppTheme.green : AppTheme.line,
            width: selected ? 1.5 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppTheme.green.withValues(alpha: 0.15),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ]
              : const [],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(height: 24, child: Center(child: icon)),
            SizedBox(height: compact ? 6 : 8),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: compact ? 12.5 : 13.5,
                fontWeight: FontWeight.w700,
                color: selected ? AppTheme.greenDeep : AppTheme.ink,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              sub,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: compact ? 10 : 11,
                fontWeight: FontWeight.w500,
                color: AppTheme.muted,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Stylised bowl illustration — 1/2/3/4 bowls representing portion size.
class _BowlStack extends StatelessWidget {
  final int count;
  const _BowlStack({required this.count});
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) const SizedBox(width: 2),
          Container(
            width: 6 + i * 2.5,
            height: 10 + i * 4.0,
            decoration: BoxDecoration(
              color: AppTheme.greenAccent,
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(4),
                bottomRight: Radius.circular(4),
                topLeft: Radius.circular(2),
                topRight: Radius.circular(2),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// 1/2/3 oil droplet icons — visualises oil level without "Light/Normal/Oily"
/// being abstract labels.
class _DropRow extends StatelessWidget {
  final int count;
  const _DropRow({required this.count});
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) const SizedBox(width: 3),
          const Icon(Icons.water_drop, color: Color(0xFFE2A946), size: 18),
        ],
      ],
    );
  }
}
