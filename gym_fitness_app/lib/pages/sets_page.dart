import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../database/app_database.dart';
import '../models/set_model.dart';
import '../providers/unit_provider.dart';
import '../widgets/edit_set_dialog.dart';
import '../widgets/sets_settings_drawer.dart';

/// Extra info shown when the exercise is opened from a workout routine.
class RoutineContext {
  final String routineName;
  final int position; // 1-based
  final int total;
  final int targetSets;
  final int targetReps;
  final String? nextExerciseName;

  const RoutineContext({
    required this.routineName,
    required this.position,
    required this.total,
    required this.targetSets,
    required this.targetReps,
    this.nextExerciseName,
  });
}

class SetsPage extends StatefulWidget {
  final int exerciseId;
  final String exerciseName;
  final String unitSetting; // "kg" or "lbs"

  /// Non-null when started from a routine. The page then pops with `true`
  /// when the user taps "Next exercise".
  final RoutineContext? routine;

  const SetsPage({
    super.key,
    required this.exerciseId,
    required this.exerciseName,
    required this.unitSetting,
    this.routine,
  });

  @override
  State<SetsPage> createState() => _SetsPageState();
}

class _SetsPageState extends State<SetsPage> with WidgetsBindingObserver {
  final TextEditingController _setController = TextEditingController();
  final TextEditingController _weightController = TextEditingController();
  final TextEditingController _repsController = TextEditingController();

  // Stopwatch state. Based on wall-clock start times, so the timers stay
  // correct even while the app is in the background.
  DateTime? _workStartTime;
  DateTime? _restStartTime;
  Duration _elapsedWork = Duration.zero;
  Duration _elapsedRest = Duration.zero;
  Timer? _uiTimer; // updates the screen every second

  bool get _isWorkRunning => _workStartTime != null;
  bool get _isRestRunning => _restStartTime != null;

  // Sets list state.
  //
  // BUG FIX (sets list sometimes missing after switching apps):
  // The old page kept a single Future in a FutureBuilder and showed
  // "No sets yet." for *any* problem, including a failed or interrupted
  // database read, and never loaded again. Now:
  //  * the list is reloaded every time the app comes back to the foreground,
  //  * the last good list stays on screen while reloading (no flicker),
  //  * a failed read shows an error with a Retry button instead of "No sets",
  //  * the database opener no longer races when several reads start at once
  //    (see AppDatabase.database),
  //  * the 1-second UI timer is cancelled when the page closes (it used to
  //    keep calling setState() on a closed page and throw errors).
  List<SetModel>? _sets;
  Object? _loadError;
  int _loadToken = 0;

  // Refreshed on every build from the Consumer below.
  String _unit = 'kg';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadSets();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _uiTimer?.cancel();
    _setController.dispose();
    _weightController.dispose();
    _repsController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadSets();
    }
  }

  Future<void> _loadSets() async {
    final token = ++_loadToken; // ignore results of older, slower loads
    try {
      final sets = await AppDatabase.instance.getSetsByExercise(widget.exerciseId);
      if (!mounted || token != _loadToken) return;
      setState(() {
        _sets = sets;
        _loadError = null;
      });
    } catch (e) {
      if (!mounted || token != _loadToken) return;
      setState(() => _loadError = e);
    }
  }

  int get _setsToday {
    final now = DateTime.now();
    return (_sets ?? [])
        .where((s) =>
            s.timestamp.year == now.year &&
            s.timestamp.month == now.month &&
            s.timestamp.day == now.day)
        .length;
  }

  // ---------- stopwatches ----------

  void _toggleStopwatch({required bool isWork}) {
    final running = isWork ? _isWorkRunning : _isRestRunning;
    running ? _pauseStopwatch(isWork: isWork) : _startStopwatch(isWork: isWork);
  }

  void _startStopwatch({required bool isWork}) {
    setState(() {
      if (isWork) {
        _workStartTime = DateTime.now();
      } else {
        _restStartTime = DateTime.now();
      }
    });
    _uiTimer ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  void _stopUiTimerIfIdle() {
    if (!_isWorkRunning && !_isRestRunning) {
      _uiTimer?.cancel();
      _uiTimer = null;
    }
  }

  void _pauseStopwatch({required bool isWork}) {
    final now = DateTime.now();
    if (isWork && _workStartTime != null) {
      _elapsedWork += now.difference(_workStartTime!);
      _workStartTime = null;
    } else if (!isWork && _restStartTime != null) {
      _elapsedRest += now.difference(_restStartTime!);
      _restStartTime = null;
    }
    _stopUiTimerIfIdle();
    setState(() {});
  }

  void _resetStopwatch({required bool isWork}) {
    if (isWork) {
      _workStartTime = null;
      _elapsedWork = Duration.zero;
    } else {
      _restStartTime = null;
      _elapsedRest = Duration.zero;
    }
    _stopUiTimerIfIdle();
    setState(() {});
  }

  Duration get _currentWorkTime => _isWorkRunning
      ? _elapsedWork + DateTime.now().difference(_workStartTime!)
      : _elapsedWork;

  Duration get _currentRestTime => _isRestRunning
      ? _elapsedRest + DateTime.now().difference(_restStartTime!)
      : _elapsedRest;

  String _formatDuration(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return hours > 0 ? '$hours:$minutes:$seconds' : '$minutes:$seconds';
  }

  // ---------- saving ----------

  Future<void> _inputSetData(UnitProvider unitProvider) async {
    final setNum = int.tryParse(_setController.text.trim());
    final reps = int.tryParse(_repsController.text.trim());
    double weight = double.tryParse(_weightController.text.trim().replaceAll(',', '.')) ?? 0;
    if (weight == 0) weight = 1; // bodyweight exercises are stored as 1

    if (setNum == null || reps == null) {
      _snack('Please fill in Set and Reps');
      return;
    }
    if (setNum < 1 || reps < 1) {
      _snack('Invalid input. Set and Reps must be at least 1');
      return;
    }

    final newSet = SetModel(
      exerciseId: widget.exerciseId,
      setNumber: setNum,
      weight: unitProvider.isMetric ? weight : weight / 2.20462,
      reps: reps,
      workTime: _currentWorkTime.inSeconds,
      restTime: _currentRestTime.inSeconds,
      timestamp: DateTime.now(),
    );

    try {
      await AppDatabase.instance.insertSet(newSet);
    } catch (e) {
      _snack('Could not save set: $e');
      return;
    }
    if (!mounted) return;

    _resetStopwatch(isWork: true);
    _resetStopwatch(isWork: false);

    // Ready for the next set: set number goes up, weight is kept.
    _setController.text = '${setNum + 1}';
    _repsController.clear();
    await _loadSets();
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  double _displayWeight(double weightInKg) =>
      _unit == 'lbs' ? weightInKg * 2.20462 : weightInKg;

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Consumer<UnitProvider>(
      builder: (context, unitProvider, child) {
        _unit = unitProvider.isMetric ? 'kg' : 'lbs';
        return Scaffold(
          appBar: AppBar(
            title: Text(widget.exerciseName),
            actions: [
              Builder(
                builder: (context) => IconButton(
                  icon: const Icon(Icons.menu),
                  onPressed: () => Scaffold.of(context).openEndDrawer(),
                ),
              ),
            ],
          ),
          endDrawer: SetsSettingsDrawer(
            exerciseId: widget.exerciseId,
            exerciseName: widget.exerciseName,
            isMetric: widget.unitSetting,
          ),
          body: RefreshIndicator(
            onRefresh: _loadSets,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.routine != null) _routineBanner(widget.routine!),
                  _inputCard(unitProvider, scheme),
                  _headerRow(scheme),
                  _setsList(scheme),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _routineBanner(RoutineContext r) {
    final scheme = Theme.of(context).colorScheme;
    final done = _setsToday;
    final complete = done >= r.targetSets;
    return Card(
      color: scheme.secondaryContainer,
      margin: const EdgeInsets.only(top: 8, bottom: 4),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${r.routineName} · ${r.position} of ${r.total}',
                    style: TextStyle(
                      color: scheme.onSecondaryContainer,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Target ${r.targetSets} × ${r.targetReps}  ·  done today: $done'
                    '${complete ? '  ✓' : ''}',
                    style: TextStyle(color: scheme.onSecondaryContainer),
                  ),
                ],
              ),
            ),
            if (r.nextExerciseName != null)
              FilledButton.icon(
                onPressed: () => Navigator.pop(context, true),
                icon: const Icon(Icons.skip_next),
                label: const Text('Next'),
              )
            else
              FilledButton.icon(
                onPressed: () => Navigator.pop(context, true),
                icon: const Icon(Icons.flag),
                label: const Text('Finish'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _inputCard(UnitProvider unitProvider, ColorScheme scheme) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          children: [
            _timerRow(isWork: true, scheme: scheme),
            const SizedBox(height: 15),
            Row(
              children: [
                Flexible(flex: 2, child: _numberField(_setController, 'Set')),
                const SizedBox(width: 4),
                Flexible(
                  flex: 5,
                  child: _numberField(_weightController, 'Weight ($_unit)', decimal: true),
                ),
                const SizedBox(width: 4),
                Flexible(flex: 3, child: _numberField(_repsController, 'Reps')),
              ],
            ),
            const SizedBox(height: 15),
            _timerRow(isWork: false, scheme: scheme),
            const SizedBox(height: 15),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => _inputSetData(unitProvider),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Input Set Data', style: TextStyle(fontSize: 22)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _numberField(TextEditingController c, String hint, {bool decimal = false}) {
    return TextField(
      controller: c,
      keyboardType: TextInputType.numberWithOptions(decimal: decimal),
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 30),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 24),
        border: const OutlineInputBorder(),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      ),
    );
  }

  Widget _timerRow({required bool isWork, required ColorScheme scheme}) {
    final running = isWork ? _isWorkRunning : _isRestRunning;
    final label = isWork
        ? (running ? 'Stop Workout' : 'Start Workout')
        : (running ? 'Stop Rest' : 'Start Rest');
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
    return Row(
      children: [
        Expanded(
          child: ElevatedButton(
            onPressed: () => _toggleStopwatch(isWork: isWork),
            style: ElevatedButton.styleFrom(
              backgroundColor: running ? Colors.red.shade600 : Colors.green.shade600,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 30),
              shape: shape,
            ),
            child: Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 22)),
          ),
        ),
        const SizedBox(width: 4),
        _valueBox(_formatDuration(isWork ? _currentWorkTime : _currentRestTime), 10, 30),
        const SizedBox(width: 4),
        ElevatedButton(
          onPressed: () => _resetStopwatch(isWork: isWork),
          style: ElevatedButton.styleFrom(
            backgroundColor: scheme.secondaryContainer,
            foregroundColor: scheme.onSecondaryContainer,
            padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 20),
            shape: shape,
          ),
          child: const Text('Reset', style: TextStyle(fontSize: 22)),
        ),
      ],
    );
  }

  Widget _headerRow(ColorScheme scheme) {
    final style = TextStyle(color: scheme.onPrimary, fontWeight: FontWeight.w600);
    Widget cell(String t) => Expanded(child: Center(child: Text(t, style: style)));
    return Card(
      color: scheme.primary,
      margin: const EdgeInsets.only(bottom: 4),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        child: Column(
          children: [
            Row(children: [cell('Set'), cell('Weight'), cell('Reps')]),
            const SizedBox(height: 2),
            Row(children: [cell('Time'), cell('Workout'), cell('Rest')]),
          ],
        ),
      ),
    );
  }

  Widget _setsList(ColorScheme scheme) {
    final sets = _sets;

    if (_loadError != null && sets == null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Text('Could not load sets.', style: TextStyle(color: scheme.error)),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _loadSets,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      );
    }
    if (sets == null) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (sets.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: Text('No sets yet.')),
      );
    }

    // Group sets by date (yyyy-MM-dd)
    final Map<String, List<SetModel>> grouped = {};
    for (final set in sets) {
      final dateKey = DateFormat('yyyy-MM-dd').format(set.timestamp);
      grouped.putIfAbsent(dateKey, () => []).add(set);
    }
    final sortedDates = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

    final headStyle = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.bold,
      color: scheme.primary,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: sortedDates.map((dateKey) {
        final dateSets = grouped[dateKey]!;
        final displayDate = DateFormat('EEE, dd MMM yyyy').format(DateTime.parse(dateKey));

        final totalSets = dateSets.length;
        final totalReps = dateSets.fold<int>(0, (sum, s) => sum + s.reps);
        final totalVolume = dateSets.fold<double>(0, (sum, s) {
          final w = s.weight == 0 ? 1.0 : s.weight; // bodyweight counted as 1
          return sum + _displayWeight(w) * s.reps;
        });
        final totalWork = dateSets.fold<int>(0, (sum, s) => sum + s.workTime);
        final totalRest = dateSets.fold<int>(0, (sum, s) => sum + s.restTime);

        return Card(
          margin: const EdgeInsets.symmetric(vertical: 6),
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            // Keeps each day's open/closed state across reloads.
            key: PageStorageKey<String>('sets-$dateKey'),
            initiallyExpanded: true,
            shape: const Border(),
            collapsedShape: const Border(),
            title: Column(
              children: [
                Text(
                  displayDate,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: scheme.primary),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(child: Text('Sets: $totalSets', textAlign: TextAlign.center, style: headStyle)),
                    Expanded(
                      flex: 2,
                      child: Text(
                        'Volume: ${totalVolume.toStringAsFixed(1)} $_unit',
                        textAlign: TextAlign.center,
                        style: headStyle,
                      ),
                    ),
                    Expanded(child: Text('Reps: $totalReps', textAlign: TextAlign.center, style: headStyle)),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Expanded(
                      child: Text('Work: ${_formatDuration(Duration(seconds: totalWork))}',
                          textAlign: TextAlign.center, style: headStyle),
                    ),
                    Expanded(
                      child: Text('Rest: ${_formatDuration(Duration(seconds: totalRest))}',
                          textAlign: TextAlign.center, style: headStyle),
                    ),
                    Expanded(
                      child: Text(
                        'Total: ${_formatDuration(Duration(seconds: totalWork + totalRest))}',
                        textAlign: TextAlign.center,
                        style: headStyle,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            children: dateSets.map((set) => _setTile(set, scheme)).toList(),
          ),
        );
      }).toList(),
    );
  }

  Widget _setTile(SetModel set, ColorScheme scheme) {
    return InkWell(
      onTap: () async {
        await showDialog<SetModel>(
          context: context,
          builder: (_) => EditSetDialog(set: set, unit: _unit),
        );
        _loadSets(); // refresh after edit or delete
      },
      child: Card(
        color: scheme.primaryContainer,
        margin: const EdgeInsets.symmetric(vertical: 3, horizontal: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(child: _valueBox('${set.setNumber}', 4, 13)),
                  Expanded(
                    child: _valueBox('${_displayWeight(set.weight).toStringAsFixed(1)} $_unit', 4, 13),
                  ),
                  Expanded(child: _valueBox('${set.reps}', 4, 13)),
                ],
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  Expanded(child: _valueBox(DateFormat('HH:mm:ss').format(set.timestamp), 4, 13)),
                  Expanded(child: _valueBox(_formatDuration(Duration(seconds: set.workTime)), 4, 13)),
                  Expanded(child: _valueBox(_formatDuration(Duration(seconds: set.restTime)), 4, 13)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _valueBox(String value, double verticalPad, double fontSize) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(minWidth: 50),
      margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
      padding: EdgeInsets.symmetric(vertical: verticalPad, horizontal: 4),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Center(
        child: Text(
          value,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: fontSize, color: scheme.onSurface),
        ),
      ),
    );
  }
}
