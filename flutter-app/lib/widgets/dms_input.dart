// A coordinate typed as degrees, minutes and seconds (seconds to 2 decimals),
// with N/S or E/W, e.g. N 12° 52' 46.27". Gives the decimal value.
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../coordinates.dart';
import '../theme.dart';

class DmsInput extends StatefulWidget {
  const DmsInput({super.key, required this.latitude, this.initial, required this.onChanged});
  final bool latitude;
  final double? initial;
  final ValueChanged<double?> onChanged;

  @override
  State<DmsInput> createState() => _DmsInputState();
}

class _DmsInputState extends State<DmsInput> {
  late bool _positive;
  late final TextEditingController _d, _m, _s;

  @override
  void initState() {
    super.initState();
    final p = widget.initial == null ? null : dmsParts(widget.initial!);
    _positive = p?.positive ?? true;
    _d = TextEditingController(text: p == null ? '' : '${p.degrees}');
    _m = TextEditingController(text: p == null ? '' : '${p.minutes}');
    _s = TextEditingController(text: p?.seconds ?? '');
  }

  @override
  void dispose() {
    _d.dispose();
    _m.dispose();
    _s.dispose();
    super.dispose();
  }

  double? get _value => dmsToDecimal(positive: _positive, degrees: _d.text, minutes: _m.text, seconds: _s.text, latitude: widget.latitude);

  void _changed() {
    setState(() {});
    widget.onChanged(_value);
  }

  Widget _part(TextEditingController c, String suffix, {bool decimals = false, double width = 64}) => SizedBox(
        width: width,
        child: TextField(
          controller: c,
          keyboardType: TextInputType.numberWithOptions(decimal: decimals),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(decimals ? r'[0-9.]' : r'[0-9]'))],
          textAlign: TextAlign.center,
          decoration: InputDecoration(suffixText: suffix, isDense: true),
          onChanged: (_) => _changed(),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final value = _value;
    final (plus, minus) = widget.latitude ? ('N', 'S') : ('E', 'W');
    final empty = _d.text.isEmpty && _m.text.isEmpty && _s.text.isEmpty;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(widget.latitude ? 'Latitude *' : 'Longitude *', style: const TextStyle(fontWeight: FontWeight.w700)),
      const SizedBox(height: 6),
      Row(children: [
        SegmentedButton<bool>(
          showSelectedIcon: false,
          style: const ButtonStyle(visualDensity: VisualDensity.compact),
          segments: [ButtonSegment(value: true, label: Text(plus)), ButtonSegment(value: false, label: Text(minus))],
          selected: {_positive},
          onSelectionChanged: (s) {
            _positive = s.first;
            _changed();
          },
        ),
        const SizedBox(width: 8),
        _part(_d, '°', width: 62),
        const SizedBox(width: 6),
        _part(_m, "'", width: 54),
        const SizedBox(width: 6),
        Expanded(child: _part(_s, '"', decimals: true)),
      ]),
      const SizedBox(height: 4),
      Text(
        empty ? 'Degrees, minutes, seconds (e.g. 12° 52\' 46.27")' : value == null ? 'Check the numbers: minutes and seconds under 60' : '${dmsText(value, latitude: widget.latitude)}  ·  ${value.toStringAsFixed(7)}',
        style: TextStyle(fontSize: 12, color: !empty && value == null ? AvColors.bad : AvColors.muted),
      ),
    ]);
  }
}
