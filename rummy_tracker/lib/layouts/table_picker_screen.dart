import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/background.dart';
import 'package:rummy_tracker/components/card_artwork.dart';
import 'package:rummy_tracker/components/sheet_top_bar.dart';
import 'package:rummy_tracker/components/table_background.dart';
import 'package:rummy_tracker/game_flow/tracking/sheet_style.dart';
import 'package:rummy_tracker/layouts/menu_intro.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';

/// Tries the tables on before one is chosen. Leaving keeps the old table.
class TablePickerScreen extends StatefulWidget {
  const TablePickerScreen({super.key});

  @override
  State<TablePickerScreen> createState() => _TablePickerScreenState();
}

class _TablePickerScreenState extends State<TablePickerScreen> {
  late CardTable _picked = context.read<BackgroundService>().table;

  void _step(int by) {
    const all = CardTable.values;
    setState(() => _picked = all[(_picked.index + by) % all.length]);
  }

  void _use() {
    context.read<BackgroundService>().choose(_picked);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final tr = context.watch<LanguageService>().translate;
    final topBar = SheetTopBar(title: tr('table_title'), closes: true);
    return Scaffold(
      backgroundColor: sheetInk,
      body: Stack(
        children: [
          Positioned.fill(child: TableBackground(table: _picked)),
          // Dimmed, so the table being tried on stands out.
          const Positioned.fill(child: ColoredBox(color: Color(0x73000A12))),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, box) {
                if (box.maxWidth > box.maxHeight && box.maxWidth > 560) {
                  return Row(
                    children: [
                      Expanded(
                        child: Column(
                          children: [
                            topBar,
                            Expanded(child: _preview(tr)),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: math.min(420, box.maxWidth * 0.5),
                        child: Center(
                          child: SingleChildScrollView(child: _panel(tr)),
                        ),
                      ),
                    ],
                  );
                }
                return Column(
                  children: [
                    topBar,
                    Expanded(child: _preview(tr)),
                    // Large text scrolls instead of pushing the table away.
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: box.maxHeight * 0.58,
                        maxWidth: 480,
                      ),
                      child: SingleChildScrollView(child: _panel(tr)),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _preview(String Function(String) tr) {
    Widget arrow(IconData icon, String label, int by) => IconButton(
      onPressed: () => _step(by),
      tooltip: tr(label),
      icon: Icon(icon, size: 30),
      style: sheetRoundButton(),
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onHorizontalDragEnd: (drag) {
        final speed = drag.primaryVelocity ?? 0;
        if (speed.abs() > 100) _step(speed < 0 ? 1 : -1);
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
        child: Row(
          children: [
            arrow(Icons.chevron_left_rounded, 'table_previous', -1),
            Expanded(
              child: FittedBox(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: ExcludeSemantics(child: _TablePreview(table: _picked)),
                ),
              ),
            ),
            arrow(Icons.chevron_right_rounded, 'table_next', 1),
          ],
        ),
      ),
    );
  }

  Widget _panel(String Function(String) tr) {
    final backgrounds = context.watch<BackgroundService>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
      child: Material(
        color: sheetPaper,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                liveRegion: true,
                child: Text(
                  tr(_picked.nameKey),
                  textAlign: TextAlign.center,
                  style: sheetText(26, height: 1.15),
                ),
              ),
              const SizedBox(height: 6),
              Center(
                child: SizedBox(
                  width: 5 * 50,
                  child: Wrap(
                    children: [
                      for (final table in CardTable.values)
                        _Swatch(
                          key: ValueKey('table-${table.name}'),
                          table: table,
                          label: tr(table.nameKey),
                          selected: table == _picked,
                          onTap: () => setState(() => _picked = table),
                        ),
                    ],
                  ),
                ),
              ),
              MergeSemantics(
                child: InkWell(
                  onTap: () => backgrounds.setEveryGame(!backgrounds.everyGame),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 52),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            tr('table_every_game'),
                            style: sheetText(18, weight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Switch(
                          key: const ValueKey('table-every-game'),
                          value: backgrounds.everyGame,
                          onChanged: backgrounds.setEveryGame,
                          activeTrackColor: sheetRed,
                          activeThumbColor: Colors.white,
                          inactiveTrackColor: const Color(0xFF77809A),
                          inactiveThumbColor: Colors.white,
                          trackOutlineColor: const WidgetStatePropertyAll(
                            Colors.transparent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              ElevatedButton(
                onPressed: _use,
                style: sheetButton(background: sheetRed, height: 56),
                child: Text(tr('table_use'), textAlign: TextAlign.center),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    super.key,
    required this.table,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final CardTable table;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: label,
    child: InkResponse(
      onTap: onTap,
      radius: 25,
      child: SizedBox.square(
        dimension: 50,
        child: Center(
          child: Container(
            width: 42,
            height: 42,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? sheetInk : Colors.transparent,
                width: 3,
              ),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: table.color,
              ),
              child: selected
                  ? const Icon(
                      Icons.check_rounded,
                      size: 22,
                      color: Colors.white,
                    )
                  : null,
            ),
          ),
        ),
      ),
    ),
  );
}

/// The menu in small, framed like a card.
class _TablePreview extends StatelessWidget {
  const _TablePreview({required this.table});

  final CardTable table;

  @override
  Widget build(BuildContext context) {
    Widget card(int suit, Size size, double degrees) => Transform.rotate(
      angle: degrees * math.pi / 180,
      child: Container(
        width: size.width,
        height: size.height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: sheetPaper,
          borderRadius: BorderRadius.circular(7),
          boxShadow: const [
            BoxShadow(
              color: Color(0x73000F19),
              offset: Offset(0, 4),
              blurRadius: 10,
            ),
          ],
        ),
        child: CustomPaint(
          size: const Size.square(26),
          painter: SuitPainter(
            suit,
            suit == 0 || suit == 3 ? sheetRed : sheetInk,
          ),
        ),
      ),
    );
    return Container(
      key: const ValueKey('table-preview'),
      width: 250,
      height: 434,
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: sheetPaper,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
            color: Color(0x8C000F19),
            offset: Offset(0, 12),
            blurRadius: 28,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: Stack(
          children: [
            Positioned.fill(child: TableBackground(table: table)),
            Positioned(
              left: 38,
              top: 40,
              child: Image.asset(menuLogo, width: 156),
            ),
            Positioned(
              left: 12,
              top: 256,
              child: card(2, const Size(84, 118), -7),
            ),
            Positioned(
              right: 12,
              top: 256,
              child: card(3, const Size(84, 118), 7),
            ),
            Positioned(
              left: 68,
              top: 240,
              child: card(0, const Size(96, 138), 0),
            ),
          ],
        ),
      ),
    );
  }
}
