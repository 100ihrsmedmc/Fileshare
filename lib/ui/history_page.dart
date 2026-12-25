import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../core/format.dart';
import '../core/l10n.dart';
import '../core/models.dart';
import 'widgets.dart';

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final strings = controller.strings;
    final items = controller.finishedTransfers;
    final active = controller.activeTransfers;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 120),
        children: [
          PageHeader(
            title: strings.tabHistory,
            subtitle: strings.transfers,
            trailing: items.isEmpty
                ? null
                : TextButton(
                    onPressed: controller.clearHistory,
                    child: Text(strings.clearHistory),
                  ),
          ),
          if (active.isNotEmpty) ...[
            SectionLabel(strings.activeTransfers),
            ...active.map(
              (task) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TransferTile(
                  task: task,
                  strings: strings,
                  onCancel: () => controller.cancel(task),
                ),
              ),
            ),
          ],
          if (items.isEmpty)
            GlassCard(
              child: EmptyState(
                icon: Icons.history,
                title: strings.noTransfers,
              ),
            )
          else
            ..._buildGroups(items, strings, controller.arabic),
        ],
      ),
    );
  }

  List<Widget> _buildGroups(
    List<TransferTask> items,
    Strings strings,
    bool arabic,
  ) {
    final widgets = <Widget>[];
    String? currentDay;
    for (final task in items) {
      final day = formatDay(task.startedAt, arabic: arabic);
      if (day != currentDay) {
        currentDay = day;
        widgets.add(SectionLabel(day));
      }
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: TransferTile(task: task, strings: strings),
        ),
      );
    }
    return widgets;
  }
}
