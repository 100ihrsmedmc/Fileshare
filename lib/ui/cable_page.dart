import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../cable/ptp.dart';
import '../cable/runner.dart';
import '../cable/usb.dart';
import '../core/theme.dart';
import 'actions.dart';
import 'widgets.dart';

/// Pulls the iPhone camera roll over the cable, using USB host mode.
class CablePage extends StatefulWidget {
  const CablePage({super.key});

  @override
  State<CablePage> createState() => _CablePageState();
}

class _CablePageState extends State<CablePage> {
  List<CableDevice> _devices = const [];
  CableRunner? _runner;
  PtpDeviceInfo? _info;
  List<PtpObject> _media = const [];
  CableProgress? _progress;
  String? _error;
  bool _scanning = false;
  bool _busy = false;

  Future<void> _scan() async {
    setState(() {
      _scanning = true;
      _error = null;
      _devices = const [];
    });
    try {
      final devices = await PtpUsb.devices();
      final candidates = devices.where((d) => d.stillImage || d.apple).toList();
      if (!mounted) return;
      setState(() => _devices = candidates.isEmpty ? devices : candidates);
    } on CableUnsupported {
      if (mounted) setState(() => _error = AppScope.of(context).strings.cableAndroidOnly);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _connect(CableDevice device) async {
    final controller = AppScope.of(context);
    final strings = controller.strings;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final granted = device.granted || await PtpUsb.requestPermission(device.id);
      if (!granted) throw PtpException('USB permission was refused');
      final transport = await PtpUsb.open(device.id);
      final runner = CableRunner(
        session: PtpSession(transport),
        destination: Directory('${controller.paths.supportDir.path}/cable'),
      );
      final info = await runner.connect();
      final media = await runner.media();
      if (!mounted) return;
      setState(() {
        _runner = runner;
        _info = info;
        _media = media;
      });
      showSnack(context, strings.cableFound(media.length));
    } catch (error) {
      if (mounted) showSnack(context, strings.cableFailed('$error'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pull() async {
    final controller = AppScope.of(context);
    final strings = controller.strings;
    final runner = _runner;
    if (runner == null) return;
    setState(() {
      _busy = true;
      _progress = null;
    });
    try {
      final files = await runner.pull(
        objects: _media,
        onProgress: (progress) {
          if (mounted) setState(() => _progress = progress);
        },
      );
      final count = await controller.importFromCable(files.map((f) => f.path).toList());
      if (!mounted) return;
      showSnack(context, count == 0 ? strings.cableNothing : strings.cableCopied(count));
      setState(() => _media = const []);
    } catch (error) {
      if (mounted) showSnack(context, strings.cableFailed('$error'));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _progress = null;
        });
      }
    }
  }

  Future<void> _disconnect() async {
    final runner = _runner;
    setState(() {
      _runner = null;
      _info = null;
      _media = const [];
      _progress = null;
    });
    await runner?.close();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppScope.of(context).strings;
    final connected = _runner != null;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 120),
        children: [
          PageHeader(title: strings.iphoneCableTitle, subtitle: strings.iphoneCableSubtitle),
          GlassCard(
            borderColor: AppColors.cyan.withValues(alpha: 0.22),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.cyan.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(Icons.cable, size: 20, color: AppColors.cyan),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    strings.cableAllowHint,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                      height: 1.55,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        connected
                            ? strings.cableConnected(_info?.toString() ?? 'iPhone')
                            : strings.cableScan,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    if (connected)
                      TextButton(
                        onPressed: _busy ? null : _disconnect,
                        child: Text(strings.cableDisconnect),
                      ),
                  ],
                ),
                if (!connected) ...[
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: _scanning || _busy ? null : _scan,
                    icon: const Icon(Icons.usb, size: 18),
                    label: Text(_scanning ? strings.cableScanning : strings.cableScan),
                  ),
                  if (_devices.isEmpty && !_scanning && _error == null)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        strings.cableNoDevices,
                        style: const TextStyle(color: AppColors.muted, fontSize: 11.5),
                      ),
                    ),
                  for (final device in _devices)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.phone_iphone, color: AppColors.mint),
                      title: Text(device.label, style: const TextStyle(fontSize: 13.5)),
                      subtitle: Text(
                        device.stillImage ? 'Still Image / PTP' : 'USB device',
                        style: const TextStyle(color: AppColors.muted, fontSize: 11),
                      ),
                      trailing: const Icon(Icons.chevron_right, size: 18),
                      onTap: _busy ? null : () => _connect(device),
                    ),
                ],
                if (connected) ...[
                  const SizedBox(height: 6),
                  Text(
                    strings.cableFound(_media.length),
                    style: const TextStyle(color: AppColors.muted, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  if (_progress != null) ...[
                    LinearProgressIndicator(value: _progress!.fraction),
                    const SizedBox(height: 8),
                    Text(
                      strings.cableProgress(
                        _progress!.index,
                        _progress!.count,
                        _progress!.name,
                      ),
                      style: const TextStyle(color: AppColors.muted, fontSize: 11.5),
                    ),
                    const SizedBox(height: 12),
                  ],
                  FilledButton.icon(
                    onPressed: _busy || _media.isEmpty ? null : _pull,
                    icon: const Icon(Icons.download, size: 18),
                    label: Text(_busy ? strings.cablePulling : strings.cablePull),
                  ),
                ],
              ],
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(
                _error!,
                style: const TextStyle(color: AppColors.amber, fontSize: 12, height: 1.5),
              ),
            ),
        ],
      ),
    );
  }
}
