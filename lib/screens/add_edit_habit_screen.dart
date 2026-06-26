import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:habit_tracker_port/state/habits_provider.dart';

// ─── Data helpers ─────────────────────────────────────────────────────────────

class _LabelCfg {
  final String id;
  final Color border, bg, text;
  const _LabelCfg(this.id, this.border, this.bg, this.text);
}

class _IconCfg {
  final String id;
  final IconData icon;
  const _IconCfg(this.id, this.icon);
}

// ─── Screen ───────────────────────────────────────────────────────────────────

class AddEditHabitScreen extends StatefulWidget {
  final Habit? habit;
  const AddEditHabitScreen({Key? key, this.habit}) : super(key: key);

  @override
  State<AddEditHabitScreen> createState() => _AddEditHabitScreenState();
}

class _AddEditHabitScreenState extends State<AddEditHabitScreen> {
  // ─── Palette ──────────────────────────────────────────────────────────────
  static const _bg     = Color(0xFFFFF6F7);
  static const _r500   = Color(0xFFF43F5E); // rose-500
  static const _r50    = Color(0xFFFFF1F2); // rose-50
  static const _r100   = Color(0xFFFFE4E6); // rose-100
  static const _r200   = Color(0xFFFECDD3); // rose-200
  static const _r300   = Color(0xFFFDA4AF); // rose-300
  static const _red50  = Color(0xFFFEF2F2); // red-50
  static const _red500 = Color(0xFFEF4444); // red-500
  static const _g800   = Color(0xFF1F2937);
  static const _g700   = Color(0xFF374151);
  static const _g400   = Color(0xFF9CA3AF);
  static const _g300   = Color(0xFFD1D5DB);

  // ─── Label config ─────────────────────────────────────────────────────────
  static const _kLabels = [
    _LabelCfg('Fitness', Color(0xFFF97316), Color(0xFFFFEDD5), Color(0xFFC2410C)),
    _LabelCfg('Wisdom',  Color(0xFF3B82F6), Color(0xFFDBEAFE), Color(0xFF1D4ED8)),
    _LabelCfg('Spirit',  Color(0xFFEAB308), Color(0xFFFEF9C3), Color(0xFFA16207)),
  ];

  // ─── Icon config ──────────────────────────────────────────────────────────
  static const _kIcons = [
    _IconCfg('briefcase',  Icons.work_outline),
    _IconCfg('heart',      Icons.favorite_border),
    _IconCfg('star',       Icons.star_border),
    _IconCfg('coffee',     Icons.coffee),
    _IconCfg('moon',       Icons.nights_stay),
    _IconCfg('sun',        Icons.wb_sunny),
    _IconCfg('music',      Icons.music_note),
    _IconCfg('book',       Icons.menu_book),
    _IconCfg('target',     Icons.my_location),
    _IconCfg('flame',      Icons.local_fire_department),
    _IconCfg('apple',      Icons.set_meal),
    _IconCfg('bike',       Icons.pedal_bike),
    _IconCfg('camera',     Icons.camera_alt),
    _IconCfg('rocket',     Icons.rocket_launch),
    _IconCfg('trendingup', Icons.trending_up),
    _IconCfg('code',       Icons.code),
    _IconCfg('compass',    Icons.explore),
    _IconCfg('feather',    Icons.edit),
    _IconCfg('gamepad',    Icons.gamepad),
    _IconCfg('footprints', Icons.directions_walk),
    _IconCfg('graduation', Icons.school),
    _IconCfg('headphones', Icons.headphones),
    _IconCfg('leaf',       Icons.eco),
    _IconCfg('lightbulb',  Icons.lightbulb_outline),
    _IconCfg('medal',      Icons.military_tech),
    _IconCfg('mic',        Icons.mic),
    _IconCfg('sprout',     Icons.spa),
    _IconCfg('smile',      Icons.sentiment_satisfied),
    _IconCfg('sparkles',   Icons.auto_awesome),
    _IconCfg('trophy',     Icons.emoji_events),
    _IconCfg('pill',       Icons.medication),
    _IconCfg('wallet',     Icons.account_balance_wallet),
    _IconCfg('timer',      Icons.timer),
    _IconCfg('treepine',   Icons.park),
    _IconCfg('clock',      Icons.access_time),
    _IconCfg('droplet',    Icons.water_drop),
    _IconCfg('utensils',   Icons.restaurant),
    _IconCfg('palette',    Icons.palette),
    _IconCfg('hammer',     Icons.build),
    _IconCfg('pawprint',   Icons.pets),
    _IconCfg('bed',        Icons.bed),
    _IconCfg('users',      Icons.group),
  ];

  static const _kDays = ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'];

  // ─── State ────────────────────────────────────────────────────────────────
  late final TextEditingController _nameCtrl;
  var _startTime = const TimeOfDay(hour: 8, minute: 30);
  var _endTime   = const TimeOfDay(hour: 9, minute: 30);
  final _selLabels = <String>[];
  var _selIcon = 'coffee';
  late Map<String, bool> _selDays;

  // ─── Lifecycle ────────────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    final h = widget.habit;
    _nameCtrl = TextEditingController(text: h?.name ?? '');
    _selDays  = {for (final d in _kDays) d: h?.days.contains(d) ?? false};
    if (h == null) return;

    final parts = h.time.split(' - ');
    if (parts.length == 2) {
      _startTime = _pt(parts[0]);
      _endTime   = _pt(parts[1]);
    }
    if (h.pointsFitness > 0) _selLabels.add('Fitness');
    if (h.pointsWisdom  > 0) _selLabels.add('Wisdom');
    if (h.pointsSpirit  > 0) _selLabels.add('Spirit');
    _selIcon = h.icon;
  }

  @override
  void dispose() { _nameCtrl.dispose(); super.dispose(); }

  // ─── Helpers ──────────────────────────────────────────────────────────────
  TimeOfDay _pt(String s) {
    final p = s.trim().split(':');
    return TimeOfDay(
      hour:   int.tryParse(p[0]) ?? 8,
      minute: p.length > 1 ? (int.tryParse(p[1]) ?? 0) : 0,
    );
  }

  String _tf(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  // ── FIX BUG #3 ───────────────────────────────────────────────────────────
  // Trước đây dùng `36 ~/ _selLabels.length` (chia nguyên) khiến phần dư bị
  // mất, ví dụ chọn 2 label -> 36~/2=18 (ổn) nhưng nếu sau này số label hoặc
  // tổng điểm thay đổi không chia hết, phần dư biến mất hoàn toàn, gây sai
  // lệch tổng điểm tích lũy ở Stats. Giờ phân bổ đều rồi rải phần dư (mỗi
  // label dư +1) cho đến khi dùng hết, đảm bảo tổng luôn đúng = 36.
  Map<String, int> _distributePoints(List<String> labels, {int total = 36}) {
    final result = {'Fitness': 0, 'Wisdom': 0, 'Spirit': 0};
    if (labels.isEmpty) return result;

    final base = total ~/ labels.length;
    var remainder = total % labels.length;

    for (final label in labels) {
      result[label] = base + (remainder > 0 ? 1 : 0);
      if (remainder > 0) remainder--;
    }
    return result;
  }

  // ─── Actions ──────────────────────────────────────────────────────────────
  bool get _canSave =>
      _nameCtrl.text.trim().isNotEmpty &&
      _selDays.values.any((v) => v) &&
      _selLabels.isNotEmpty;

  void _save() {
    if (!_canSave) return;
    final prov = Provider.of<HabitsProvider>(context, listen: false);
    final days = _kDays.where((d) => _selDays[d]!).toList();

    // FIX BUG #3: dùng hàm phân bổ có xử lý remainder thay vì chia nguyên trực tiếp
    final pts = _distributePoints(_selLabels);

    final habit = Habit(
      id:            widget.habit?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
      name:          _nameCtrl.text.trim(),
      icon:          _selIcon,
      time:          '${_tf(_startTime)} - ${_tf(_endTime)}',
      days:          days,
      completedDays: widget.habit?.completedDays ?? [],
      pointsFitness: pts['Fitness']!,
      pointsWisdom:  pts['Wisdom']!,
      pointsSpirit:  pts['Spirit']!,
    );
    widget.habit == null ? prov.addHabit(habit) : prov.updateHabit(habit);
    // cả Add lẫn Edit đều về root như navigate("/")
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _delete() {
    if (widget.habit == null) return;
    Provider.of<HabitsProvider>(context, listen: false).removeHabit(widget.habit!.id);
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _pickTime(bool isStart) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _startTime : _endTime,
    );
    if (picked != null) {
      setState(() => isStart ? _startTime = picked : _endTime = picked);
    }
  }

  // ─── Build ────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 100),
                physics: const BouncingScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildName(),
                    const SizedBox(height: 20),
                    _buildDays(),
                    const SizedBox(height: 20),
                    _buildTimeframe(),
                    const SizedBox(height: 20),
                    _buildLabels(),
                    const SizedBox(height: 20),
                    _buildIconGrid(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _buildSaveBtn(),
    );
  }

  // ─── Header ───────────────────────────────────────────────────────────────
  Widget _buildHeader() => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.06),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
      ],
    ),
    padding: const EdgeInsets.fromLTRB(24, 32, 24, 16),
    child: Row(
      children: [
        // AddHabit: navigate(-1) | EditHabit: navigate("/")
        _circleBtn(
          Icons.chevron_left,
          () {
            if (widget.habit != null) {
              Navigator.of(context).popUntil((route) => route.isFirst);
            } else {
              Navigator.of(context).pop();
            }
          },
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            widget.habit != null ? 'Edit Habit' : 'Add Habit',
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: _g800,
            ),
          ),
        ),
        // Delete button: red-50 bg, red-500 icon
        if (widget.habit != null)
          _circleBtn(
            Icons.delete_outline,
            _delete,
            iconSize: 20,
            bgColor: _red50,
            iconColor: _red500,
          ),
      ],
    ),
  );

  Widget _circleBtn(
    IconData icon,
    VoidCallback onTap, {
    double iconSize = 24,
    Color bgColor = _r50,
    Color iconColor = _r500,
  }) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle),
          child: Icon(icon, color: iconColor, size: iconSize),
        ),
      );

  // ─── Section label ────────────────────────────────────────────────────────
  Widget _secLabel(String t) => Text(t,
      style: const TextStyle(
          fontSize: 14, fontWeight: FontWeight.bold, color: _g700));

  // ─── Task Name ────────────────────────────────────────────────────────────
  Widget _buildName() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _secLabel('Task name'),
      const SizedBox(height: 12),
      TextField(
        controller: _nameCtrl,
        onChanged: (_) => setState(() {}),
        style: const TextStyle(
            fontWeight: FontWeight.bold, fontSize: 15, color: _g800),
        decoration: InputDecoration(
          hintText: 'e.g. Study ReactJS',
          hintStyle: const TextStyle(
              color: _g300, fontWeight: FontWeight.bold),
          filled: true,
          fillColor: Colors.white,
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: _r100),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: _r300, width: 2),
          ),
          contentPadding: const EdgeInsets.symmetric(
              horizontal: 16, vertical: 16),
        ),
      ),
    ],
  );

  // ─── Days ─────────────────────────────────────────────────────────────────
  Widget _buildDays() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _secLabel('Days'),
      const SizedBox(height: 12),
      LayoutBuilder(builder: (_, c) {
        final sz = (c.maxWidth - 6 * 8) / 7;
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: _kDays.map((day) {
            final active = _selDays[day] ?? false;
            return GestureDetector(
              onTap: () => setState(() => _selDays[day] = !active),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: sz,
                height: sz,
                decoration: BoxDecoration(
                  color: active ? _r500 : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: active ? _r500 : Colors.transparent,
                    width: 2,
                  ),
                  boxShadow: active
                      ? [BoxShadow(
                          color: _r200.withOpacity(0.7),
                          blurRadius: 8,
                          offset: const Offset(0, 2))]
                      : null,
                ),
                child: Center(
                  child: Text(day,
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: active ? Colors.white : _g400)),
                ),
              ),
            );
          }).toList(),
        );
      }),
    ],
  );

  // ─── Timeframe ────────────────────────────────────────────────────────────
  Widget _buildTimeframe() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _secLabel('Timeframe'),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(child: _timeBtn(_startTime, true)),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Text('to',
                style: TextStyle(color: _g400, fontWeight: FontWeight.bold)),
          ),
          Expanded(child: _timeBtn(_endTime, false)),
        ],
      ),
    ],
  );

  Widget _timeBtn(TimeOfDay t, bool isStart) => GestureDetector(
    onTap: () => _pickTime(isStart),
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _r100),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.03), blurRadius: 4),
        ],
      ),
      alignment: Alignment.center,
      child: Text(_tf(t),
          style: const TextStyle(
              fontWeight: FontWeight.bold, fontSize: 16, color: _g800)),
    ),
  );

  // ─── Labels ───────────────────────────────────────────────────────────────
  Widget _buildLabels() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _secLabel('Labels'),
          const Text('Auto-distributes 36 pts',
              style: TextStyle(fontSize: 12, color: _g400)),
        ],
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 12,
        runSpacing: 8,
        children: _kLabels.map((cfg) {
          final active = _selLabels.contains(cfg.id);
          return GestureDetector(
            onTap: () => setState(() =>
                active ? _selLabels.remove(cfg.id) : _selLabels.add(cfg.id)),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding: const EdgeInsets.symmetric(
                  horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: active ? cfg.bg : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: active ? cfg.border : Colors.transparent,
                  width: 2,
                ),
              ),
              child: Text(cfg.id,
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: active ? cfg.text : _g400)),
            ),
          );
        }).toList(),
      ),
    ],
  );

  // ─── Icon grid ────────────────────────────────────────────────────────────
  Widget _buildIconGrid() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _secLabel('Icon'),
      const SizedBox(height: 8),
      GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 6,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
        ),
        itemCount: _kIcons.length,
        itemBuilder: (_, i) {
          final cfg    = _kIcons[i];
          final active = _selIcon == cfg.id;
          return GestureDetector(
            onTap: () => setState(() => _selIcon = cfg.id),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              decoration: BoxDecoration(
                color: active ? _r500 : Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: active
                    ? [BoxShadow(
                        color: _r200.withOpacity(0.7),
                        blurRadius: 8,
                        offset: const Offset(0, 2))]
                    : null,
              ),
              child: Icon(cfg.icon,
                  size: 22, color: active ? Colors.white : _g400),
            ),
          );
        },
      ),
    ],
  );

  // ─── Save button ──────────────────────────────────────────────────────────
  Widget _buildSaveBtn() => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
      child: GestureDetector(
        onTap: _canSave ? _save : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 56,
          decoration: BoxDecoration(
            color: _canSave ? _r500 : _r500.withOpacity(0.5),
            borderRadius: BorderRadius.circular(16),
            boxShadow: _canSave
                ? [BoxShadow(
                    color: _r200.withOpacity(0.8),
                    blurRadius: 12,
                    offset: const Offset(0, 4))]
                : null,
          ),
          alignment: Alignment.center,
          child: const Text('Save',
              style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 18)),
        ),
      ),
    ),
  );
}