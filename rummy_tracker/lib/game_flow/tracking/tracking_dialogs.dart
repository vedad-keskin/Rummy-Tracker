import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/game_flow/score_validation.dart';
import 'package:rummy_tracker/game_flow/tracking/sheet_style.dart';
import 'package:rummy_tracker/offline_db/language_service.dart';
import 'package:rummy_tracker/offline_db/player_service.dart';

/// Opens [builder] as a slip of paper from the bottom of the screen.
Future<T?> showPaperSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool dismissible = true,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  isDismissible: dismissible,
  enableDrag: dismissible,
  useSafeArea: true,
  backgroundColor: sheetPaper,
  barrierColor: Colors.black.withValues(alpha: 0.6),
  constraints: const BoxConstraints(maxWidth: 560),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
  ),
  builder: builder,
);

/// Title, message, content and actions of a paper sheet. Scrolls when tall,
/// and stays clear of the keyboard.
class PaperSheet extends StatelessWidget {
  final String title;
  final String? message;
  final List<Widget> children;

  const PaperSheet({
    super.key,
    required this.title,
    this.message,
    this.children = const [],
  });

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        24,
        20,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: sheetText(26, height: 1.1)),
          if (message != null) ...[
            const SizedBox(height: 10),
            Text(
              message!,
              style: sheetText(17, weight: FontWeight.w500, height: 1.35),
            ),
          ],
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    ),
  );
}

class PaperTextButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;

  const PaperTextButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      foregroundColor: sheetInk,
      minimumSize: const Size(64, 50),
      textStyle: sheetText(18, weight: FontWeight.w600),
    ),
    child: Text(label),
  );
}

InputDecoration _fieldDecoration({required String hint, String? error}) =>
    InputDecoration(
      hintText: hint,
      hintStyle: sheetText(18, weight: FontWeight.w500, color: sheetMuted),
      errorText: error,
      errorMaxLines: 3,
      errorStyle: sheetText(15, weight: FontWeight.w600, color: sheetRed),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide.none,
      ),
    );

/// White field for a player name; [taken] shows that someone has it already.
class PaperNameField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool autofocus;
  final bool taken;
  final VoidCallback onChanged;
  final VoidCallback onSubmitted;

  const PaperNameField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.autofocus,
    required this.taken,
    required this.onChanged,
    required this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    final language = context.watch<LanguageService>();
    return TextField(
      controller: controller,
      focusNode: focusNode,
      autofocus: autofocus,
      textCapitalization: TextCapitalization.words,
      style: sheetText(18, weight: FontWeight.w600),
      cursorColor: sheetInk,
      decoration: _fieldDecoration(
        hint: language.translate('sheet_new_name'),
        error: taken ? language.translate('player_already_exists') : null,
      ),
      onChanged: (_) => onChanged(),
      onSubmitted: (_) => onSubmitted(),
    );
  }
}

/// Asks before something that cannot be undone; true when confirmed.
Future<bool> confirmTrackingAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  required String cancelLabel,
}) async {
  final confirmed = await showPaperSheet<bool>(
    context,
    builder: (sheetContext) => PaperSheet(
      title: title,
      message: message,
      children: [
        ElevatedButton(
          onPressed: () => Navigator.of(sheetContext).pop(true),
          style: sheetButton(background: sheetRed),
          child: Text(confirmLabel),
        ),
        const SizedBox(height: 4),
        PaperTextButton(
          label: cancelLabel,
          onPressed: () => Navigator.of(sheetContext).pop(false),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// Everyone in this game, with a way to remove them or add someone. Both
/// close the sheet first, then call back.
Future<void> showPlayersSheet(
  BuildContext context, {
  required List<Player> players,
  required VoidCallback onAdd,
  required ValueChanged<Player> onRemove,
}) {
  final language = context.read<LanguageService>();
  final canRemove = players.length > 2;
  return showPaperSheet<void>(
    context,
    builder: (sheetContext) => PaperSheet(
      title: language.translate('sheet_players'),
      message: language.translate(
        canRemove ? 'sheet_players_hint' : 'sheet_players_min',
      ),
      children: [
        for (final player in players)
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    player.name,
                    style: sheetText(19, weight: FontWeight.w600),
                  ),
                ),
                if (canRemove)
                  TextButton(
                    key: ValueKey('remove-${player.id}'),
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      onRemove(player);
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: sheetRed,
                      minimumSize: const Size(64, 48),
                      textStyle: sheetText(17, weight: FontWeight.w600),
                    ),
                    child: Text(language.translate('sheet_remove')),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        ElevatedButton(
          onPressed: () {
            Navigator.of(sheetContext).pop();
            onAdd();
          },
          style: sheetButton(background: sheetInk),
          child: Text(language.translate('sheet_add_player')),
        ),
        const SizedBox(height: 4),
        PaperTextButton(
          label: language.translate('sheet_done'),
          onPressed: () => Navigator.of(sheetContext).pop(),
        ),
      ],
    ),
  );
}

/// Asks how many points a late joiner starts with; null when cancelled.
Future<int?> showStartingPointsSheet(
  BuildContext context, {
  required String title,
  String? message,
}) => showPaperSheet<int>(
  context,
  builder: (_) => _StartingPointsSheet(title: title, message: message),
);

class _StartingPointsSheet extends StatefulWidget {
  final String title;
  final String? message;

  const _StartingPointsSheet({required this.title, required this.message});

  @override
  State<_StartingPointsSheet> createState() => _StartingPointsSheetState();
}

class _StartingPointsSheetState extends State<_StartingPointsSheet> {
  final _points = TextEditingController();
  final _focus = FocusNode();
  String? _error;

  @override
  void dispose() {
    _points.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Not every number keyboard has a minus.
  void _changeSign() {
    final text = _points.text;
    final changed = text.startsWith('-') ? text.substring(1) : '-$text';
    _points.value = TextEditingValue(
      text: changed,
      selection: TextSelection.collapsed(offset: changed.length),
    );
    setState(() => _error = null);
    _focus.requestFocus();
  }

  void _submit() {
    final text = _points.text.trim();
    // Untouched counts as 0, as it does on the sheet.
    final points = text.isEmpty ? '0' : text;
    final error = scoreError(points, const []);
    if (error == null) {
      Navigator.of(context).pop(parseScore(points));
      return;
    }
    setState(() => _error = error);
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final tr = context.watch<LanguageService>().translate;
    final error = _error;
    return PaperSheet(
      title: widget.title,
      message: widget.message,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey('start-points'),
                controller: _points,
                focusNode: _focus,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  signed: true,
                ),
                textInputAction: TextInputAction.done,
                style: sheetText(18, weight: FontWeight.w600),
                cursorColor: sheetInk,
                decoration: _fieldDecoration(
                  hint: '0',
                  error: error == null ? null : tr(error),
                ),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                // Keeps the keyboard up while the points are refused.
                onEditingComplete: () {},
                onSubmitted: (_) => _submit(),
              ),
            ),
            const SizedBox(width: 10),
            ElevatedButton(
              key: const ValueKey('start-sign'),
              onPressed: _changeSign,
              style: sheetButton(background: sheetInk, fontSize: 18),
              child: Text('+/\u2212', semanticsLabel: tr('sheet_sign')),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ElevatedButton(
          onPressed: _submit,
          style: sheetButton(background: sheetRed),
          child: Text(tr('sheet_add_player')),
        ),
        const SizedBox(height: 4),
        PaperTextButton(
          label: tr('sheet_back'),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

/// Picks a roster player not yet in the game, or creates one by name.
/// [beforeAdd] gets the name first; on false nobody is created and the sheet
/// stays open.
Future<Player?> showAddPlayerSheet(
  BuildContext context, {
  required PlayerService playerService,
  required Set<String> activeIds,
  Future<bool> Function(String name)? beforeAdd,
}) async {
  final available = (await playerService.loadPlayers())
      .where((p) => !activeIds.contains(p.id))
      .toList();
  if (!context.mounted) return null;
  return showPaperSheet<Player>(
    context,
    builder: (_) => _AddPlayerSheet(
      playerService: playerService,
      activeIds: activeIds,
      available: available,
      beforeAdd: beforeAdd,
    ),
  );
}

class _AddPlayerSheet extends StatefulWidget {
  final PlayerService playerService;
  final Set<String> activeIds;
  final List<Player> available;
  final Future<bool> Function(String name)? beforeAdd;

  const _AddPlayerSheet({
    required this.playerService,
    required this.activeIds,
    required this.available,
    required this.beforeAdd,
  });

  @override
  State<_AddPlayerSheet> createState() => _AddPlayerSheetState();
}

class _AddPlayerSheetState extends State<_AddPlayerSheet> {
  final _name = TextEditingController();
  final _nameFocus = FocusNode();
  bool _saving = false;
  bool _taken = false;

  @override
  void dispose() {
    _name.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  Future<void> _pick(Player player) async {
    if (_saving) return;
    _saving = true;
    await _finish(player.name, () async => player);
  }

  Future<void> _finish(String name, Future<Player> Function() load) async {
    final add = await widget.beforeAdd?.call(name) ?? true;
    if (!add || !mounted) {
      _saving = false;
      return;
    }
    final player = await load();
    if (mounted) Navigator.of(context).pop(player);
  }

  Future<void> _submit() async {
    final name = _name.text.trim();
    if (name.isEmpty || _saving) return;
    _saving = true;
    final current = await widget.playerService.loadPlayers();
    final existing = current
        .where((p) => p.name.toLowerCase() == name.toLowerCase())
        .firstOrNull;
    if (existing != null && widget.activeIds.contains(existing.id)) {
      _saving = false;
      if (mounted) {
        setState(() => _taken = true);
        // Stay in the field, ready for another name.
        _nameFocus.requestFocus();
      }
      return;
    }
    await _finish(
      existing?.name ?? name,
      () async =>
          existing ??
          (await widget.playerService.addPlayer(current, name)).last,
    );
  }

  @override
  Widget build(BuildContext context) {
    final language = context.watch<LanguageService>();
    return PaperSheet(
      title: language.translate('sheet_add_player'),
      children: [
        for (final player in widget.available)
          TextButton(
            key: ValueKey('add-${player.id}'),
            onPressed: () => _pick(player),
            style: TextButton.styleFrom(
              foregroundColor: sheetInk,
              minimumSize: const Size.fromHeight(50),
              padding: EdgeInsets.zero,
              shape: const RoundedRectangleBorder(),
              textStyle: sheetText(19, weight: FontWeight.w600),
            ),
            child: Row(
              children: [
                Expanded(child: Text(player.name)),
                const Icon(Icons.add_rounded, size: 26),
              ],
            ),
          ),
        if (widget.available.isNotEmpty) const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: PaperNameField(
                controller: _name,
                focusNode: _nameFocus,
                // With nobody to pick, typing a name is the only way.
                autofocus: widget.available.isEmpty,
                taken: _taken,
                onChanged: () {
                  if (_taken) setState(() => _taken = false);
                },
                onSubmitted: _submit,
              ),
            ),
            const SizedBox(width: 10),
            ElevatedButton(
              onPressed: _submit,
              style: sheetButton(background: sheetInk, fontSize: 18),
              child: Text(language.translate('sheet_add')),
            ),
          ],
        ),
        const SizedBox(height: 4),
        PaperTextButton(
          label: language.translate('sheet_cancel'),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
