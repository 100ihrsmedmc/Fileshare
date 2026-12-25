import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../core/format.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../net/protocol.dart';
import '../state/controller.dart';
import 'actions.dart';
import 'peer_sheet.dart';
import 'scan_page.dart';
import 'widgets.dart';

class SendPage extends StatelessWidget {
  const SendPage({super.key});

  Future<void> _joinByAddress(BuildContext context) async {
    final controller = AppScope.of(context);
    final strings = controller.strings;
    final field = TextEditingController(
      text: controller.primaryAddress == null
          ? ''
          : '${controller.primaryAddress}:${controller.port}',
    );
    final target = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.joinByAddress),
        content: TextField(
          controller: field,
          autofocus: true,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(hintText: '192.168.43.1:45213'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(field.text.trim()),
            child: Text(strings.connect),
          ),
        ],
      ),
    );
    field.dispose();
    if (target == null || target.isEmpty || !context.mounted) return;
    final parts = target.split(':');
    final host = parts.first;
    final port = parts.length > 1
        ? int.tryParse(parts[1]) ?? controller.port
        : controller.port;
    await _connect(context, host, port);
  }

  Future<void> _connect(
    BuildContext context,
    String host,
    int port, {
    String? code,
  }) async {
    final controller = AppScope.of(context);
    final strings = controller.strings;
    try {
      await controller.connectManually(host: host, port: port, code: code);
      if (context.mounted) showSnack(context, strings.connect);
    } on PairingRequired catch (need) {
      if (!context.mounted) return;
      final entered = await askPairingCode(context, need.remote.name);
      if (entered == null || entered.isEmpty || !context.mounted) return;
      await _connect(context, host, port, code: entered);
      return;
    } catch (error) {
      if (context.mounted) {
        showSnack(context, '${strings.connectionFailed}: $error');
      }
    }
  }

  Future<void> _scanQr(BuildContext context) async {
    final value = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const ScanPage()),
    );
    if (value == null || !context.mounted) return;
    final link = JoinLink.tryParse(value);
    if (link == null) {
      showSnack(context, AppScope.of(context).strings.connectionFailed);
      return;
    }
    await _connect(context, link.host, link.port, code: link.code);
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final strings = controller.strings;
    final peers = controller.peers;
    final staged = controller.stagedFiles;
    final active = controller.activeTransfers;
    final stagedBytes = staged.fold<int>(0, (sum, item) => sum + item.size);

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 120),
        children: [
          PageHeader(
            title: 'Fileshare',
            subtitle: strings.tagline,
            trailing: Pill(
              label: strings.localOnly,
              icon: Icons.wifi_tethering,
              dense: true,
            ),
          ),
          GlassCard(
            padding: const EdgeInsets.fromLTRB(18, 20, 18, 12),
            child: Column(
              children: [
                RadarPulse(
                  size: 156,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${peers.where((peer) => peer.isAlive).length}',
                        style: const TextStyle(
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                          height: 1,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        strings.devicesCount,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        strings.nearbyDevices,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    Pill(
                      label: strings.thisDevice,
                      icon: Icons.smartphone,
                      color: AppColors.cyan,
                      dense: true,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (peers.isEmpty)
                  EmptyState(
                    icon: Icons.radar,
                    title: strings.noDevices,
                    subtitle: strings.noDevicesHint,
                  )
                else
                  ...peers.map(
                    (peer) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _PeerRow(
                        peer: peer,
                        onTap: () => showPeerSheet(context, peer),
                      ),
                    ),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _scanQr(context),
                        icon: const Icon(Icons.qr_code_scanner, size: 18),
                        label: Text(strings.scanQr),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 44),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _joinByAddress(context),
                        icon: const Icon(Icons.link, size: 18),
                        label: Text(
                          strings.joinByAddress,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 44),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SectionLabel(
            strings.stagedFiles,
            trailing: staged.isEmpty
                ? null
                : TextButton(
                    onPressed: controller.clearStaged,
                    child: Text(strings.clearAll),
                  ),
          ),
          if (staged.isEmpty)
            GlassCard(
              child: Row(
                children: [
                  const Icon(Icons.add_circle_outline, color: AppColors.muted),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      strings.noStagedFiles,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12.5,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            GlassCard(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  for (final item in staged)
                    ListTile(
                      dense: true,
                      leading: Icon(
                        iconForFile(item.name),
                        color: AppColors.cyan,
                        size: 20,
                      ),
                      title: Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13.5),
                      ),
                      subtitle: Text(
                        formatBytes(item.size),
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 11.5,
                        ),
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => controller.unstage(item.id),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 14),
          GradientTile(
            label: staged.isEmpty
                ? strings.chooseFiles
                : '${strings.chooseFiles} · ${formatBytes(stagedBytes)}',
            icon: staged.isEmpty ? Icons.add_rounded : Icons.add_circle,
            onTap: () => pickFilesToStage(context),
          ),
          if (staged.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.surfaceAlt,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.line),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.touch_app_outlined,
                    size: 18,
                    color: AppColors.mint,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      strings.tapDeviceToSend,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          SectionLabel(strings.transfers),
          if (active.isEmpty)
            GlassCard(
              child: Text(
                strings.noTransfers,
                style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
              ),
            )
          else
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
      ),
    );
  }
}

class _PeerRow extends StatelessWidget {
  const _PeerRow({required this.peer, required this.onTap});

  final Peer peer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onTap,
      background: AppColors.surfaceAlt,
      radius: 18,
      borderColor: peer.isAlive
          ? AppColors.mint.withValues(alpha: 0.22)
          : AppColors.line,
      child: Row(
        children: [
          DeviceAvatar(
            label: peer.name,
            platform: platformName(peer.platform),
            dimmed: !peer.isAlive,
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  peer.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${peer.address}:${peer.port}',
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          if (peer.isAlive)
            Pill(
              label: AppScope.of(context).strings.online,
              color: AppColors.mint,
              dense: true,
            )
          else
            const Icon(Icons.chevron_right, color: AppColors.muted, size: 20),
        ],
      ),
    );
  }
}
