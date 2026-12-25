import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../core/theme.dart';
import 'actions.dart';
import 'widgets.dart';

Future<void> showPeerSheet(BuildContext context, Peer peer) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => PeerSheet(peer: peer),
  );
}

class PeerSheet extends StatefulWidget {
  const PeerSheet({super.key, required this.peer});

  final Peer peer;

  @override
  State<PeerSheet> createState() => _PeerSheetState();
}

class _PeerSheetState extends State<PeerSheet> {
  List<SharedItem>? _remote;
  bool _loading = false;
  bool _failed = false;
  String? _pullingId;

  Future<void> _send() async {
    final controller = AppScope.of(context);
    final ok = await withPairing(
      context,
      (code) => controller.sendStagedTo(widget.peer, code: code),
    );
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
      showSnack(context, controller.strings.sending);
    }
  }

  Future<void> _loadRemote() async {
    final controller = AppScope.of(context);
    setState(() {
      _loading = true;
      _failed = false;
    });
    List<SharedItem>? files;
    final ok = await withPairing(context, (code) async {
      files = await controller.browse(widget.peer, code: code);
    });
    if (!mounted) return;
    setState(() {
      _loading = false;
      _failed = !ok && files == null;
      _remote = files;
    });
  }

  Future<void> _pull(SharedItem item) async {
    final controller = AppScope.of(context);
    final strings = controller.strings;
    setState(() => _pullingId = item.id);
    ReceivedItem? saved;
    final ok = await withPairing(context, (code) async {
      saved = await controller.pullFile(widget.peer, item, code: code);
    });
    if (!mounted) return;
    setState(() => _pullingId = null);
    if (ok && saved != null) {
      showSnack(context, '${strings.receivedFiles}: ${saved!.name}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final strings = controller.strings;
    final staged = controller.stagedFiles;
    final stagedBytes = staged.fold<int>(0, (sum, item) => sum + item.size);

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              DeviceAvatar(
                label: widget.peer.name,
                platform: platformName(widget.peer.platform),
                size: 52,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.peer.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${widget.peer.address}:${widget.peer.port}',
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Pill(
                label: platformName(widget.peer.platform) == 'ios'
                    ? 'iPhone'
                    : (platformName(widget.peer.platform) == 'android'
                        ? 'Android'
                        : 'Device'),
                color: platformName(widget.peer.platform) == 'ios'
                    ? AppColors.violet
                    : AppColors.mint,
                dense: true,
              ),
            ],
          ),
          const SizedBox(height: 20),
          GradientTile(
            label: staged.isEmpty
                ? strings.chooseFiles
                : '${strings.sendNow} · ${staged.length} · ${formatBytes(stagedBytes)}',
            icon: staged.isEmpty ? Icons.add_rounded : Icons.send_rounded,
            onTap: staged.isEmpty
                ? () async {
                    await pickFilesToStage(context);
                    if (mounted) setState(() {});
                  }
                : _send,
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _loading ? null : _loadRemote,
            icon: const Icon(Icons.folder_open_outlined, size: 18),
            label: Text(strings.browseFiles),
          ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (_failed)
            EmptyState(
              icon: Icons.error_outline,
              title: strings.connectionFailed,
              subtitle: strings.cannotReach,
            ),
          if (_remote != null && !_loading)
            Padding(
              padding: const EdgeInsets.only(top: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionLabel(strings.theirFiles),
                  if (_remote!.isEmpty)
                    EmptyState(
                      icon: Icons.inbox_outlined,
                      title: strings.noTheirFiles,
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 300),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: _remote!.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final item = _remote![index];
                          return GlassCard(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  iconForFile(item.name),
                                  color: AppColors.cyan,
                                  size: 20,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      Text(
                                        formatBytes(item.size),
                                        style: const TextStyle(
                                          color: AppColors.muted,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (_pullingId == item.id)
                                  const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                else
                                  IconButton(
                                    onPressed: () => _pull(item),
                                    icon: const Icon(Icons.download_rounded),
                                    color: AppColors.mint,
                                    tooltip: strings.download,
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

IconData iconForFile(String name) {
  final parts = name.split('.');
  final ext = parts.length > 1 ? parts.last.toLowerCase() : '';
  const images = ['jpg', 'jpeg', 'png', 'gif', 'webp', 'heic', 'bmp', 'svg'];
  const videos = ['mp4', 'mov', 'mkv', 'avi', 'webm', '3gp'];
  const audio = ['mp3', 'wav', 'm4a', 'aac', 'flac', 'ogg', 'opus'];
  const docs = ['pdf', 'doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx', 'txt', 'md', 'csv'];
  const archives = ['zip', 'rar', '7z', 'tar', 'gz', 'apk', 'ipa'];
  if (images.contains(ext)) return Icons.image_outlined;
  if (videos.contains(ext)) return Icons.movie_outlined;
  if (audio.contains(ext)) return Icons.audiotrack_outlined;
  if (docs.contains(ext)) return Icons.description_outlined;
  if (archives.contains(ext)) return Icons.folder_zip_outlined;
  return Icons.insert_drive_file_outlined;
}
