import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:rummy_tracker/background.dart';

/// The cloth every page lies on: [table], or the chosen one.
class TableBackground extends StatelessWidget {
  const TableBackground({super.key, this.table});

  final CardTable? table;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 400),
    curve: Curves.easeInOut,
    decoration: BoxDecoration(
      gradient: (table ?? context.watch<BackgroundService>().table).light,
    ),
  );
}
