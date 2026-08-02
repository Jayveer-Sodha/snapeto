import 'package:flutter/material.dart';
import '../main.dart';
import '../services/macros_service.dart';
import '../theme/app_theme.dart';

/// Bottom sheet with a search box and the full 1,014-dish INDB list.
/// Returns the chosen DishEntry, or null on cancel.
class DishPickerSheet extends StatefulWidget {
  const DishPickerSheet({super.key});

  static Future<DishEntry?> open(BuildContext context) {
    return showModalBottomSheet<DishEntry>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => const DishPickerSheet(),
    );
  }

  @override
  State<DishPickerSheet> createState() => _DishPickerSheetState();
}

class _DishPickerSheetState extends State<DishPickerSheet> {
  final _query = TextEditingController();
  List<DishEntry> _all = [];
  List<DishEntry> _filtered = [];

  @override
  void initState() {
    super.initState();
    _all = services.macros.all.toList()
      ..sort((a, b) => a.displayName.compareTo(b.displayName));
    _filtered = _all.take(50).toList();
    _query.addListener(_filter);
  }

  void _filter() {
    final q = _query.text.toLowerCase().trim();
    if (q.isEmpty) {
      setState(() => _filtered = _all.take(50).toList());
      return;
    }
    setState(() {
      _filtered = _all
          .where((d) =>
              d.displayName.toLowerCase().contains(q) ||
              d.key.contains(q.replaceAll(' ', '_')))
          .take(100)
          .toList();
    });
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return FractionallySizedBox(
      heightFactor: 0.85,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.line,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Row(
                children: [
                  Text('Pick a dish',
                      style: t.titleLarge?.copyWith(fontSize: 18)),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                controller: _query,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: 'Search 1,014 dishes…',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _query.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 18),
                          onPressed: () => _query.clear(),
                        )
                      : null,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _filtered.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 40),
                      child: Text(
                        'No dishes match "${_query.text}"',
                        style: t.bodyMedium,
                        textAlign: TextAlign.center,
                      ),
                    )
                  : ListView.builder(
                      itemCount: _filtered.length,
                      itemBuilder: (_, i) {
                        final d = _filtered[i];
                        return ListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 2),
                          title: Text(
                            d.displayName,
                            style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 14,
                                fontWeight: FontWeight.w500),
                          ),
                          subtitle: Text(
                            '${d.serving} · ${d.perServing.kcal.toStringAsFixed(0)} kcal',
                            style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 11,
                                color: AppTheme.muted),
                          ),
                          trailing: const Icon(Icons.add_rounded,
                              color: AppTheme.green),
                          onTap: () => Navigator.of(context).pop(d),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
