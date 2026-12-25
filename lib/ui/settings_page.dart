import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../core/theme.dart';
import '../state/controller.dart';
import 'widgets.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final TextEditingController _name = TextEditingController();
  bool _initialised = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialised) {
      _name.text = AppScope.of(context).settings.deviceName;
      _initialised = true;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _editPort(AppController controller) async {
    final strings = controller.strings;
    final field = TextEditingController(text: '${controller.settings.port}');
    final value = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.port),
        content: TextField(
          controller: field,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(hintText: '45213'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(int.tryParse(field.text)),
            child: Text(strings.connect),
          ),
        ],
      ),
    );
    field.dispose();
    if (value != null) await controller.setPort(value);
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final strings = controller.strings;
    final settings = controller.settings;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 120),
        children: [
          PageHeader(title: strings.tabSettings, subtitle: 'Fileshare 1.0.0'),
          SectionLabel(strings.deviceName),
          GlassCard(
            padding: const EdgeInsets.all(10),
            child: TextField(
              controller: _name,
              textInputAction: TextInputAction.done,
              onSubmitted: (value) => controller.setDeviceName(value),
              decoration: InputDecoration(
                hintText: strings.deviceName,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                suffixIcon: IconButton(
                  icon: const Icon(Icons.check_rounded),
                  color: AppColors.mint,
                  onPressed: () => controller.setDeviceName(_name.text),
                ),
              ),
            ),
          ),
          SectionLabel(strings.language),
          GlassCard(
            padding: const EdgeInsets.all(10),
            child: SegmentedButton<String>(
              segments: [
                ButtonSegment(
                  value: 'en',
                  label: Text(strings.languageEnglish),
                ),
                ButtonSegment(
                  value: 'ar',
                  label: Text(strings.languageArabic),
                ),
              ],
              selected: {strings.localeCode},
              showSelectedIcon: false,
              onSelectionChanged: (selection) =>
                  controller.setArabic(selection.first == 'ar'),
            ),
          ),
          SectionLabel(strings.pairingCode),
          GlassCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                SwitchListTile(
                  value: settings.rememberPeers,
                  onChanged: controller.setRememberPeers,
                  title: Text(
                    strings.rememberDevice,
                    style: const TextStyle(fontSize: 14),
                  ),
                  subtitle: Text(
                    strings.pairingCodeHint,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.muted,
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  title: Text(
                    strings.port,
                    style: const TextStyle(fontSize: 14),
                  ),
                  subtitle: Text(
                    '${controller.port}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.muted,
                    ),
                  ),
                  trailing: const Icon(Icons.edit_outlined, size: 18),
                  onTap: () => _editPort(controller),
                ),
                const Divider(height: 1),
                ListTile(
                  title: Text(
                    strings.pairingCode,
                    style: const TextStyle(fontSize: 14),
                  ),
                  subtitle: Text(
                    controller.pairingCode,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.muted,
                      letterSpacing: 3,
                    ),
                  ),
                  trailing: const Icon(Icons.refresh, size: 18),
                  onTap: controller.rotatePairingCode,
                ),
              ],
            ),
          ),
          SectionLabel(strings.about),
          GlassCard(
            child: Text(
              strings.aboutText,
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.6,
                color: AppColors.muted,
              ),
            ),
          ),
          const SizedBox(height: 10),
          GlassCard(
            borderColor: AppColors.amber.withValues(alpha: 0.25),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.usb_rounded,
                      size: 18,
                      color: AppColors.amber,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        strings.cableTitle,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  strings.cableText,
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.65,
                    color: AppColors.muted,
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
