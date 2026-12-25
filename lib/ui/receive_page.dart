import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../app.dart';
import '../core/format.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../net/protocol.dart';
import '../state/controller.dart';
import 'actions.dart';
import 'peer_sheet.dart';
import 'widgets.dart';

class ReceivePage extends StatefulWidget {
  const ReceivePage({super.key});

  @override
  State<ReceivePage> createState() => _ReceivePageState();
}

class _ReceivePageState extends State<ReceivePage> {
  JoinLink? _link;
  Uri? _webUri;
  String _linkKey = '';

  void _syncLink(AppController controller) {
    final key = '${controller.pairingCode}|${controller.port}';
    if (key == _linkKey) return;
    _linkKey = key;
    controller.buildJoinLink().then((link) {
      if (mounted) setState(() => _link = link);
    });
    controller.buildWebUri().then((uri) {
      if (mounted) setState(() => _webUri = uri);
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final strings = controller.strings;
    _syncLink(controller);
    final link = _link;
    final code = controller.pairingCode;
    final received = controller.received;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 120),
        children: [
          PageHeader(
            title: strings.tabReceive,
            subtitle: strings.receiveExplanation,
          ),
          GlassCard(
            borderColor: controller.isReceiving
                ? AppColors.mint.withValues(alpha: 0.28)
                : AppColors.line,
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    gradient: controller.isReceiving
                        ? AppColors.receiveGradient
                        : null,
                    color: controller.isReceiving ? null : AppColors.surfaceAlt,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(
                    controller.isReceiving
                        ? Icons.wifi_tethering
                        : Icons.wifi_tethering_off,
                    size: 22,
                    color: controller.isReceiving
                        ? const Color(0xFF04170F)
                        : AppColors.muted,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        controller.isReceiving
                            ? strings.receiveOn
                            : strings.receiveOff,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15.5,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${strings.address}: '
                        '${controller.primaryAddress ?? '—'}:${controller.port}',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: controller.isReceiving,
                  onChanged: (_) => controller.toggleReceiving(),
                ),
              ],
            ),
          ),
          SectionLabel(
            strings.pairingCode,
            trailing: IconButton(
              onPressed: controller.rotatePairingCode,
              icon: const Icon(Icons.refresh, size: 16),
              color: AppColors.muted,
              visualDensity: VisualDensity.compact,
              tooltip: strings.pairingCode,
            ),
          ),
          GlassCard(
            padding: const EdgeInsets.fromLTRB(8, 18, 8, 12),
            child: Column(
              children: [
                Text(
                  code.length == 6
                      ? '${code.substring(0, 3)} ${code.substring(3)}'
                      : code,
                  style: monoStyle(size: 34, color: AppColors.mint),
                ),
                const SizedBox(height: 10),
                Text(
                  strings.pairingCodeHint,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 6),
                TextButton.icon(
                  onPressed: () => copyText(context, code),
                  icon: const Icon(Icons.copy_rounded, size: 15),
                  label: Text(strings.copy),
                ),
              ],
            ),
          ),
          if (link != null) ...[
            const SizedBox(height: 12),
            GlassCard(
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: QrImageView(
                      data: link.encode(),
                      version: QrVersions.auto,
                      size: 176,
                      gapless: true,
                      backgroundColor: Colors.white,
                      eyeStyle: const QrEyeStyle(
                        eyeShape: QrEyeShape.square,
                        color: Color(0xFF070A0F),
                      ),
                      dataModuleStyle: const QrDataModuleStyle(
                        dataModuleShape: QrDataModuleShape.square,
                        color: Color(0xFF070A0F),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    strings.qrHint,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_webUri != null) ...[
            const SizedBox(height: 12),
            GlassCard(
              borderColor: AppColors.cyan.withValues(alpha: 0.22),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: QrImageView(
                      data: _webUri.toString(),
                      version: QrVersions.auto,
                      size: 88,
                      gapless: true,
                      backgroundColor: Colors.white,
                      eyeStyle: const QrEyeStyle(
                        eyeShape: QrEyeShape.square,
                        color: Color(0xFF070A0F),
                      ),
                      dataModuleStyle: const QrDataModuleStyle(
                        dataModuleShape: QrDataModuleShape.square,
                        color: Color(0xFF070A0F),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.public,
                              size: 14,
                              color: AppColors.cyan,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              strings.browserAccess,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          strings.browserAccessHint,
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 11,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 6),
                        SelectableText(
                          _webUri.toString(),
                          style: monoStyle(size: 11, color: AppColors.cyan),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          SectionLabel(
            strings.receivedFiles,
            trailing: received.isEmpty
                ? null
                : TextButton(
                    onPressed: controller.clearReceived,
                    child: Text(strings.clearAll),
                  ),
          ),
          if (received.isEmpty)
            GlassCard(
              child: EmptyState(
                icon: Icons.inbox_outlined,
                title: strings.noReceivedFiles,
                subtitle: strings.savedWhere,
              ),
            )
          else ...[
            ...received.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _ReceivedTile(item: item),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 6, right: 6),
              child: Text(
                strings.savedWhere,
                style: const TextStyle(
                  color: AppColors.muted,
                  fontSize: 11,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ReceivedTile extends StatelessWidget {
  const _ReceivedTile({required this.item});

  final ReceivedItem item;

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final strings = controller.strings;
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.violet.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              iconForFile(item.name),
              size: 19,
              color: AppColors.violet,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${formatBytes(item.size)} · ${strings.receivedFrom} ${item.from} · ${formatClock(item.at)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => shareReceivedFile(context, item),
            icon: const Icon(Icons.ios_share_rounded, size: 19),
            tooltip: strings.share,
            color: AppColors.cyan,
          ),
          IconButton(
            onPressed: () => controller.deleteReceived(item),
            icon: const Icon(Icons.delete_outline, size: 19),
            tooltip: strings.delete,
            color: AppColors.muted,
          ),
        ],
      ),
    );
  }
}
