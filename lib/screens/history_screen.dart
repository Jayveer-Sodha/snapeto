import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../main.dart';
import '../theme/app_theme.dart';
import '../utils/responsive.dart';
import 'day_view_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late DateTime _month;
  Set<DateTime> _daysWithMeals = {};
  bool _loading = true;
  int _streak = 0;

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    _month = DateTime(n.year, n.month, 1);
    _load();
    services.mealsRev.addListener(_load);
  }

  @override
  void dispose() {
    services.mealsRev.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final set = await services.db.daysWithMealsInMonth(_month);
    final streak = await _computeStreak();
    if (!mounted) return;
    setState(() {
      _daysWithMeals = set;
      _streak = streak;
      _loading = false;
    });
  }

  Future<int> _computeStreak() async {
    var d = DateTime.now();
    d = DateTime(d.year, d.month, d.day);
    var count = 0;
    for (var i = 0; i < 365; i++) {
      final meals = await services.db.mealsForDay(d);
      if (meals.isEmpty) break;
      count++;
      d = d.subtract(const Duration(days: 1));
    }
    return count;
  }

  void _shiftMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta, 1);
      _loading = true;
    });
    _load();
  }

  void _openDay(DateTime day) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => DayViewScreen(day: day)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final monthLabel = DateFormat('MMMM y').format(_month);
    return Scaffold(
      body: SafeArea(
        child: PageContainer(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(0, 12, 0, 40),
            children: [
              Text('History', style: t.displayLarge?.copyWith(fontSize: 38)),
              const SizedBox(height: 20),
              _MonthHeader(
                month: monthLabel,
                onPrev: () => _shiftMonth(-1),
                onNext: () => _shiftMonth(1),
              ),
              const SizedBox(height: 14),
              _Calendar(
                month: _month,
                daysWithMeals: _daysWithMeals,
                onTap: _openDay,
                loading: _loading,
              ),
              const SizedBox(height: 28),
              if (_streak > 0)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.greenSoft,
                    borderRadius: BorderRadius.circular(AppTheme.rCard),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppTheme.green,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Center(
                          child: Text('🔥', style: TextStyle(fontSize: 22)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$_streak-day streak',
                              style: t.titleLarge?.copyWith(
                                color: AppTheme.greenDeep,
                                fontSize: 17,
                              ),
                            ),
                            Text(
                              _streak == 1
                                  ? 'Start of something — log a meal tomorrow to extend it.'
                                  : "You've logged a meal every day for $_streak days.",
                              style: t.bodyMedium?.copyWith(
                                color: AppTheme.greenDeep
                                    .withValues(alpha: 0.75),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MonthHeader extends StatelessWidget {
  final String month;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  const _MonthHeader(
      {required this.month, required this.onPrev, required this.onNext});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Row(
      children: [
        Text(month, style: t.titleLarge?.copyWith(fontSize: 18)),
        const Spacer(),
        _NavBtn(icon: Icons.chevron_left_rounded, onTap: onPrev),
        const SizedBox(width: 6),
        _NavBtn(icon: Icons.chevron_right_rounded, onTap: onNext),
      ],
    );
  }
}

class _NavBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _NavBtn({required this.icon, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: AppTheme.surface2,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 18, color: AppTheme.ink2),
      ),
    );
  }
}

class _Calendar extends StatelessWidget {
  final DateTime month;
  final Set<DateTime> daysWithMeals;
  final ValueChanged<DateTime> onTap;
  final bool loading;
  const _Calendar({
    required this.month,
    required this.daysWithMeals,
    required this.onTap,
    required this.loading,
  });

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final firstWeekday = DateTime(month.year, month.month, 1).weekday; // Mon=1
    final daysInMonth = DateUtils.getDaysInMonth(month.year, month.month);
    final prevMonth = DateTime(month.year, month.month - 1, 1);
    final daysInPrev = DateUtils.getDaysInMonth(prevMonth.year, prevMonth.month);
    // Build 6 weeks × 7 days = 42 cells
    final cells = <_Cell>[];
    for (var i = 0; i < firstWeekday - 1; i++) {
      final day = daysInPrev - (firstWeekday - 2) + i;
      cells.add(_Cell(
        date: DateTime(prevMonth.year, prevMonth.month, day),
        inMonth: false,
      ));
    }
    for (var d = 1; d <= daysInMonth; d++) {
      cells.add(_Cell(
        date: DateTime(month.year, month.month, d),
        inMonth: true,
      ));
    }
    while (cells.length < 42) {
      final last = cells.last.date;
      final next = last.add(const Duration(days: 1));
      cells.add(_Cell(date: next, inMonth: false));
    }

    return Column(
      children: [
        Row(
          children: const [
            _Wk('M'), _Wk('T'), _Wk('W'), _Wk('T'), _Wk('F'), _Wk('S'), _Wk('S'),
          ],
        ),
        const SizedBox(height: 8),
        for (var row = 0; row < 6; row++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                for (var col = 0; col < 7; col++)
                  Expanded(
                    child: _DayCell(
                      cell: cells[row * 7 + col],
                      today: today,
                      hasMeal:
                          daysWithMeals.contains(cells[row * 7 + col].date),
                      onTap: () => onTap(cells[row * 7 + col].date),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Wk extends StatelessWidget {
  final String label;
  const _Wk(this.label);
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Center(
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 10,
            color: AppTheme.muted,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.4,
          ),
        ),
      ),
    );
  }
}

class _Cell {
  final DateTime date;
  final bool inMonth;
  const _Cell({required this.date, required this.inMonth});
}

class _DayCell extends StatelessWidget {
  final _Cell cell;
  final DateTime today;
  final bool hasMeal;
  final VoidCallback onTap;
  const _DayCell({
    required this.cell,
    required this.today,
    required this.hasMeal,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final isToday = DateUtils.isSameDay(cell.date, today);
    final inFuture = cell.date.isAfter(today);
    final isOff = !cell.inMonth || inFuture;
    Color bg;
    Color fg;
    FontWeight fw = FontWeight.w500;
    Color? dotColor;
    BoxBorder? border;
    if (isToday) {
      bg = AppTheme.green;
      fg = Colors.white;
      fw = FontWeight.w800;
      dotColor = hasMeal ? Colors.white : null;
      border = null;
    } else if (hasMeal) {
      bg = Colors.transparent;
      fg = AppTheme.greenDeep;
      fw = FontWeight.w700;
      dotColor = AppTheme.green;
      border = Border.all(color: AppTheme.greenSoft, width: 1.4);
    } else if (isOff) {
      bg = Colors.transparent;
      fg = AppTheme.muted.withValues(alpha: 0.3);
    } else {
      bg = Colors.transparent;
      fg = AppTheme.ink2;
    }
    return Padding(
      padding: const EdgeInsets.all(3),
      child: GestureDetector(
        onTap: isOff && !hasMeal ? null : onTap,
        child: AspectRatio(
          aspectRatio: 1,
          child: Container(
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(12),
              border: border,
              boxShadow: isToday
                  ? [
                      BoxShadow(
                        color: AppTheme.green.withValues(alpha: 0.35),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text(
                  '${cell.date.day}',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    color: fg,
                    fontWeight: fw,
                  ),
                ),
                if (dotColor != null)
                  Positioned(
                    bottom: 6,
                    child: Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        color: dotColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
