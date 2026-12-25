import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../app.dart';
import '../core/theme.dart';
import 'actions.dart';
import 'widgets.dart';

/// Cable-first screen: anything that travels on a USB stick or an SSD.
class UsbPage extends StatefulWidget {
  const UsbPage({super.key});

  @override
  State<UsbPage> createState() => _UsbPageState();
}

class _UsbPageState extends State<UsbPage> {
  bool _busy = false;

  Future<void> _export() async {
    final controller = AppScope.of(context);
    final strings = controller.strings;
    try {
      final picked = await FilePicker.pickFiles();
      final paths = picked
          .map((file) => file.path)
          .whereType<String>()
          .toList(growable: false);
      if (paths.isEmpty) return;
      // The OS "Save to Files" sheet is the only writer that can reach a USB
      // drive on both platforms: app sandboxes cannot hold a raw volume path.
      await SharePlus.instance.share(
        ShareParams(
          files: [for (final path in paths) XFile(path)],
          subject: 'Fileshare',
        ),
      );
      if (mounted) showSnack(context, strings.usbStepExportHint);
    } catch (error) {
      if (mounted) showSnack(context, '$error');
    }
  }

  Future<void> _import() async {
    final controller = AppScope.of(context);
    final strings = controller.strings;
    setState(() => _busy = true);
    try {
      final picked = await FilePicker.pickFiles();
      final paths = picked.map((file) => file.path).whereType<String>();
      if (paths.isEmpty) return;
      final count = await controller.importFromDrive(paths.toList());
      if (!mounted) return;
      showSnack(
        context,
        count == 0 ? strings.usbNothingNew : strings.usbImported(count),
      );
    } catch (error) {
      if (mounted) showSnack(context, '$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final strings = controller.strings;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 120),
        children: [
          PageHeader(title: strings.tabUsb, subtitle: strings.usbSubtitle),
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
                  child: const Icon(
                    Icons.usb,
                    size: 20,
                    color: AppColors.cyan,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.usbWhyTitle,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        strings.usbWhyBody,
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                          height: 1.55,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _StepCard(
            step: '1',
            title: strings.usbStepExport,
            hint: strings.usbStepExportHint,
            actionLabel: strings.usbExportAction,
            icon: Icons.save_alt,
            onPressed: _busy ? null : _export,
          ),
          const SizedBox(height: 12),
          _StepCard(
            step: '2',
            title: strings.usbStepImport,
            hint: strings.usbStepImportHint,
            actionLabel: strings.usbImportAction,
            icon: Icons.file_download_outlined,
            onPressed: _busy ? null : _import,
            busy: _busy,
          ),
          const SizedBox(height: 14),
          GlassCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.photo_camera_back_outlined,
                  size: 16,
                  color: AppColors.amber,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    strings.usbPhotosTip,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 11.5,
                      height: 1.5,
                    ),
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

class _StepCard extends StatelessWidget {
  const _StepCard({
    required this.step,
    required this.title,
    required this.hint,
    required this.actionLabel,
    required this.icon,
    required this.onPressed,
    this.busy = false,
  });

  final String step;
  final String title;
  final String hint;
  final String actionLabel;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.mint.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  step,
                  style: const TextStyle(
                    color: AppColors.mint,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            hint,
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 12,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onPressed,
              icon: busy
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(icon, size: 17),
              label: Text(actionLabel),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
