import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../app.dart';
import '../cable/afc.dart';
import '../cable/link.dart';
import '../cable/ptp.dart';
import '../cable/runner.dart';
import '../cable/usb.dart';
import '../core/format.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import 'actions.dart';
import 'widgets.dart';

/// One screen for the wired lane: pair with the iPhone, then move photos and
/// any other file over the cable.
class CablePage extends StatefulWidget {
  const CablePage({super.key});

  @override
  State<CablePage> createState() => _CablePageState();
}

class _CablePageState extends State<CablePage> {
  CableTransport? _transport;
  CableLink? _link;
  Afc? _documents;
  Afc? _media;
  String _mediaRoot = '/DCIM';
  List<AfcEntry> _photos = const [];
  List<AfcEntry> _files = const [];

  bool _busy = false;
  String? _stage;
  String? _error;
  double? _progress;

  @override
  void dispose() {
    _transport?.close();
    super.dispose();
  }

  Future<void> _connect() async {
    final controller = AppScope.of(context);
    final strings = controller.strings;
    setState(() {
      _busy = true;
      _error = null;
      _stage = 'usb';
      _progress = null;
    });
    try {
      final devices = await PtpUsb.devices();
      if (devices.isEmpty) throw CableException(strings.cableNoDevices);
      final device = devices.firstWhere(
        (d) => d.apple || d.stillImage,
        orElse: () => devices.first,
      );
      final granted = device.granted || await PtpUsb.requestPermission(device.id);
      if (!granted) throw CableException(strings.cablePairHint);

      final transport = await PtpUsb.open(device.id, mode: 'mux');
      _transport = transport;
      final link = await CableLink.open(
        pipe: transport,
        startTls: transport.startTls,
        stopTls: transport.stopTls,
        store: controller.pairing,
        onStage: (stage) {
          if (mounted) setState(() => _stage = stage);
        },
      );

      final docs = await link.appDocuments();
      final files = await docs.afc.entries('/');
      final media = await link.mediaArea();
      final photos = await _collect(media.afc, media.root, depth: 2);

      if (!mounted) return;
      setState(() {
        _link = link;
        _documents = docs.afc;
        _media = media.afc;
        _mediaRoot = media.root;
        _files = files.where((entry) => !entry.isDir).toList();
        _photos = photos;
        _stage = null;
      });
    } catch (error) {
      if (mounted) {
        final text = '$error';
        setState(() {
          _error = text.contains('no matching USB interface')
              ? strings.cableNoInterface
              : text;
          _stage = null;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _disconnect() async {
    final transport = _transport;
    setState(() {
      _link = null;
      _documents = null;
      _media = null;
      _files = const [];
      _photos = const [];
      _transport = null;
      _error = null;
    });
    await transport?.close();
  }

  Future<List<AfcEntry>> _collect(Afc afc, String path, {int depth = 2}) async {
    final entries = await afc.entries(path);
    final out = <AfcEntry>[];
    for (final entry in entries) {
      final child = path.endsWith('/') ? '$path${entry.name}' : '$path/${entry.name}';
      if (entry.isDir) {
        if (depth > 0) out.addAll(await _collect(afc, child, depth: depth - 1));
      } else {
        final name = child.startsWith('$_mediaRoot/')
            ? child.substring(_mediaRoot.length + 1)
            : entry.name;
        out.add(AfcEntry(name: name, size: entry.size, isDir: false));
      }
    }
    return out;
  }

  Future<void> _copyPhotos() async {
    final controller = AppScope.of(context);
    final strings = controller.strings;
    final afc = _media;
    if (afc == null) return;
    setState(() {
      _busy = true;
      _progress = 0;
      _error = null;
    });
    try {
      final staging = Directory('${controller.paths.supportDir.path}/cable');
      await staging.create(recursive: true);
      final saved = <String>[];
      for (var i = 0; i < _photos.length; i++) {
        final photo = _photos[i];
        final bytes = await afc.pull('$_mediaRoot/${photo.name}');
        final file = File('${staging.path}/${photo.name.split('/').last}');
        await file.writeAsBytes(bytes);
        saved.add(file.path);
        if (mounted) setState(() => _progress = (i + 1) / _photos.length);
      }
      final count = await controller.importFromCable(saved);
      if (!mounted) return;
      showSnack(context, count == 0 ? strings.cableNothing : strings.cableCopied(count));
      setState(() => _photos = const []);
    } catch (error) {
      if (mounted) setState(() => _error = strings.cableFailed('$error'));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _progress = null;
        });
      }
    }
  }

  Future<void> _sendFile() async {
    final controller = AppScope.of(context);
    final strings = controller.strings;
    final afc = _documents;
    if (afc == null) return;
    setState(() => _busy = true);
    try {
      final picked = await FilePicker.pickFiles();
      final path = picked.isEmpty ? null : picked.first.path;
      if (path == null) return;
      final bytes = await File(path).readAsBytes();
      await afc.push('/${path.split(Platform.pathSeparator).last}', bytes);
      final files = await afc.entries('/');
      if (!mounted) return;
      setState(() => _files = files.where((entry) => !entry.isDir).toList());
      showSnack(context, strings.cableCopied(1));
    } catch (error) {
      if (mounted) showSnack(context, strings.cableFailed('$error'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pullFile(AfcEntry entry) async {
    final controller = AppScope.of(context);
    final strings = controller.strings;
    final afc = _documents;
    if (afc == null) return;
    setState(() => _busy = true);
    try {
      final bytes = await afc.pull('/${entry.name}');
      final staging = Directory('${controller.paths.supportDir.path}/cable');
      await staging.create(recursive: true);
      final file = File('${staging.path}/${entry.name}');
      await file.writeAsBytes(bytes);
      final count = await controller.importFromCable([file.path]);
      if (!mounted) return;
      showSnack(context, count == 0 ? strings.cableNothing : strings.cableCopied(count));
    } catch (error) {
      if (mounted) showSnack(context, strings.cableFailed('$error'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Photos also come out over PTP, which needs no pairing at all.
  Future<void> _cameraMode() async {
    final controller = AppScope.of(context);
    final strings = controller.strings;
    setState(() {
      _busy = true;
      _error = null;
      _stage = 'ptp';
    });
    try {
      final devices = await PtpUsb.devices();
      if (devices.isEmpty) throw CableException(strings.cableNoDevices);
      final device = devices.firstWhere(
        (d) => d.stillImage || d.apple,
        orElse: () => devices.first,
      );
      final granted = device.granted || await PtpUsb.requestPermission(device.id);
      if (!granted) throw CableException(strings.cablePairHint);
      final transport = await PtpUsb.open(device.id);
      final runner = CableRunner(
        session: PtpSession(transport),
        destination: Directory('${controller.paths.supportDir.path}/cable'),
      );
      await runner.connect();
      final files = await runner.pull();
      await runner.close();
      final count = await controller.importFromCable(files.map((f) => f.path).toList());
      if (!mounted) return;
      showSnack(context, count == 0 ? strings.cableNothing : strings.cableCopied(count));
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _stage = null;
        });
      }
    }
  }

  String _banner(Strings strings) {
    switch (_stage) {
      case 'trust':
        return strings.cableStageTrust;
      case 'pair':
        return strings.cableStagePair;
      case final stage?:
        return strings.cableStage(stage);
    }
    return _link == null ? strings.cablePairHint : strings.cableLinkLive;
  }

  Widget _count(int value) =>
      Text('$value', style: const TextStyle(fontSize: 12, color: AppColors.faint));

  @override
  Widget build(BuildContext context) {
    if (Platform.isIOS) return const _IosSide();
    final strings = AppScope.of(context).strings;
    final connected = _link != null;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
        children: [
          PageHeader(title: strings.tabCable, subtitle: strings.iphoneCableSubtitle),
          const SizedBox(height: 20),
          _LinkCard(
            model: _link?.deviceName,
            version: _link?.productVersion,
            connected: connected,
            banner: _banner(strings),
            idleLabel: strings.cableIdle,
            liveLabel: strings.cableLinkLive,
            connectLabel: strings.cableConnect,
            disconnectLabel: strings.cableDisconnect,
            onConnect: _busy ? null : _connect,
            onDisconnect: _busy ? null : _disconnect,
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: const TextStyle(color: AppColors.amber, fontSize: 12, height: 1.5),
            ),
            Text(
              strings.cableCableHint,
              style: const TextStyle(color: AppColors.faint, fontSize: 12, height: 1.5),
            ),
            Row(
              children: [
                TextButton(
                  onPressed: _busy ? null : _connect,
                  child: Text(strings.cableRetry),
                ),
                TextButton(
                  onPressed: _busy ? null : _cameraMode,
                  child: Text(strings.cableCameraFallback),
                ),
              ],
            ),
          ],
          const SizedBox(height: 24),
          SectionLabel(
            strings.cablePhotosTitle,
            trailing: _photos.isEmpty ? null : _count(_photos.length),
          ),
          if (_progress != null) ...[
            const SizedBox(height: 4),
            LinearProgressIndicator(value: _progress, minHeight: 2),
            const SizedBox(height: 12),
          ],
          if (_photos.isEmpty)
            Text(
              strings.cableEmpty,
              style: const TextStyle(color: AppColors.faint, fontSize: 12),
            )
          else
            FilledButton.icon(
              onPressed: _busy || !connected ? null : _copyPhotos,
              icon: const Icon(Icons.download, size: 16),
              label: Text(strings.cableCopyPhotos),
            ),
          const SizedBox(height: 24),
          SectionLabel(
            strings.cableFilesTitle,
            trailing: _files.isEmpty ? null : _count(_files.length),
          ),
          if (connected) ...[
            OutlinedButton.icon(
              onPressed: _busy ? null : _sendFile,
              icon: const Icon(Icons.upload, size: 16),
              label: Text(strings.cableSendFile),
            ),
            const SizedBox(height: 4),
          ],
          for (final entry in _files)
            InkWell(
              onTap: _busy ? null : () => _pullFile(entry),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    const Icon(
                      Icons.insert_drive_file_outlined,
                      size: 16,
                      color: AppColors.faint,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        entry.name,
                        style: const TextStyle(fontSize: 13),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      formatBytes(entry.size),
                      style: const TextStyle(fontSize: 12, color: AppColors.faint),
                    ),
                  ],
                ),
              ),
            ),
          if (!connected)
            Text(
              strings.cableFilesHint,
              style: const TextStyle(color: AppColors.faint, fontSize: 12, height: 1.5),
            ),
        ],
      ),
    );
  }
}

/// The one rich element on the screen: the two ends of the cable, joined.
class _LinkCard extends StatelessWidget {
  const _LinkCard({
    required this.model,
    required this.version,
    required this.connected,
    required this.banner,
    required this.idleLabel,
    required this.liveLabel,
    required this.connectLabel,
    required this.disconnectLabel,
    required this.onConnect,
    required this.onDisconnect,
  });

  final String? model;
  final String? version;
  final bool connected;
  final String banner;
  final String idleLabel;
  final String liveLabel;
  final String connectLabel;
  final String disconnectLabel;
  final VoidCallback? onConnect;
  final VoidCallback? onDisconnect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Chip(
                icon: Icons.phone_iphone,
                label: model ?? 'iPhone',
                detail: version == null ? null : 'iOS $version',
                active: connected,
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 22, left: 12, right: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 1,
                          color: connected ? AppColors.accent : AppColors.line,
                        ),
                      ),
                      Container(
                        width: 6,
                        height: 6,
                        margin: const EdgeInsets.symmetric(horizontal: 6),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: connected ? AppColors.accent : AppColors.faint,
                        ),
                      ),
                      Expanded(
                        child: Container(
                          height: 1,
                          color: connected ? AppColors.accent : AppColors.line,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const _Chip(
                icon: Icons.smartphone,
                label: 'Fileshare',
                detail: null,
                active: true,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            connected ? liveLabel : idleLabel,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 4),
          Text(
            banner,
            style: const TextStyle(fontSize: 12, color: AppColors.faint, height: 1.5),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: connected ? onDisconnect : onConnect,
            child: Text(connected ? disconnectLabel : connectLabel),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.icon,
    required this.label,
    required this.detail,
    required this.active,
  });

  final IconData icon;
  final String label;
  final String? detail;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: AppColors.surfaceAlt,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.line),
          ),
          child: Icon(icon, size: 20, color: active ? AppColors.text : AppColors.faint),
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: 76,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              color: active ? AppColors.text : AppColors.faint,
            ),
          ),
        ),
        if (detail != null)
          Text(
            detail!,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10, color: AppColors.faint),
          ),
      ],
    );
  }
}

/// On the iPhone the cable is driven from the other end: this app only needs
/// to show, and hold, the files the Android side pulls.
class _IosSide extends StatefulWidget {
  const _IosSide();

  @override
  State<_IosSide> createState() => _IosSideState();
}

class _IosSideState extends State<_IosSide> {
  List<File> _files = const [];
  Directory? _folder;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// A hosted container (LiveContainer, TrollStore wrappers, SideStore) can move
  /// the sandbox, so try every folder Flutter hands us before giving up.
  Future<Directory?> _resolveFolder() async {
    final candidates = <Directory>[];
    try {
      candidates.add(await getApplicationDocumentsDirectory());
    } catch (_) {
      // fall through to the other roots
    }
    try {
      candidates.add(await getApplicationSupportDirectory());
    } catch (_) {
      // nothing to add
    }
    for (final candidate in candidates) {
      try {
        if (!candidate.existsSync()) candidate.createSync(recursive: true);
        return candidate;
      } catch (_) {
        continue;
      }
    }
    return null;
  }

  Future<void> _load() async {
    final folder = await _resolveFolder();
    if (folder == null) {
      if (mounted) setState(() => _folder = null);
      return;
    }
    List<File> files = const [];
    try {
      files = folder.listSync().whereType<File>().toList()
        ..sort((a, b) => a.path.compareTo(b.path));
    } catch (_) {
      files = const [];
    }
    if (mounted) {
      setState(() {
        _folder = folder;
        _files = files;
      });
    }
  }

  Future<void> _addFiles() async {
    final strings = AppScope.of(context).strings;
    final folder = _folder ?? await _resolveFolder();
    if (folder == null) {
      if (mounted) showSnack(context, strings.iosFolderUnavailable);
      return;
    }
    final picked = await FilePicker.pickFiles();
    var added = 0;
    for (final picked0 in picked) {
      final path = picked0.path;
      if (path == null) continue;
      final name = path.split(Platform.pathSeparator).last;
      final target = File('${folder.path}/$name');
      if (target.absolute.path == File(path).absolute.path) {
        added++;
        continue;
      }
      try {
        await File(path).copy(target.path);
        added++;
      } catch (_) {
        continue;
      }
    }
    await _load();
    if (mounted && added > 0) showSnack(context, strings.iosAdded(added));
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppScope.of(context).strings;
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
        children: [
          PageHeader(title: strings.tabCable, subtitle: strings.iosSideTitle),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.surface,
              border: Border.all(color: AppColors.line),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.iosSideTitle,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 6),
                Text(
                  strings.iosSideBody,
                  style: const TextStyle(fontSize: 12, color: AppColors.faint, height: 1.6),
                ),
                const SizedBox(height: 12),
                Text(
                  strings.iosSideDropHint,
                  style: const TextStyle(fontSize: 12, color: AppColors.muted, height: 1.6),
                ),
                const SizedBox(height: 12),
                Text(
                  strings.iosAddFileHint,
                  style: const TextStyle(fontSize: 12, color: AppColors.faint, height: 1.6),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _addFiles,
                  icon: const Icon(Icons.add, size: 16),
                  label: Text(strings.iosAddFile),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          SectionLabel(
            strings.cableFilesTitle,
            trailing: _files.isEmpty ? null : Text('${_files.length}',
                style: const TextStyle(fontSize: 12, color: AppColors.faint)),
          ),
          if (_files.isEmpty)
            Text(
              strings.iosSideEmpty,
              style: const TextStyle(color: AppColors.faint, fontSize: 12),
            ),
          for (final file in _files)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  const Icon(Icons.insert_drive_file_outlined,
                      size: 16, color: AppColors.faint),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      file.uri.pathSegments.last,
                      style: const TextStyle(fontSize: 13),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    formatBytes(file.lengthSync()),
                    style: const TextStyle(fontSize: 12, color: AppColors.faint),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: _load,
            child: Text(strings.refresh),
          ),
        ],
      ),
    );
  }
}
