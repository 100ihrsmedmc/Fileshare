import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../core/models.dart';
import '../core/theme.dart';
import '../state/controller.dart';
import 'widgets.dart';

void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

Future<void> pickFilesToStage(BuildContext context) async {
  final controller = AppScope.of(context);
  final strings = controller.strings;
  try {
    final result = await FilePicker.pickFiles();
    final files = result
        .where((file) => file.path != null)
        .map((file) => File(file.path!))
        .toList(growable: false);
    if (files.isEmpty) {
      if (context.mounted) showSnack(context, strings.fileTooBig);
      return;
    }
    controller.stageFiles(files);
  } catch (error) {
    if (context.mounted) showSnack(context, '$error');
  }
}

/// Runs [action], asking for a pairing code when the peer requires one.
Future<bool> withPairing(
  BuildContext context,
  Future<void> Function(String? code) action,
) async {
  final strings = AppScope.of(context).strings;
  try {
    await action(null);
    return true;
  } on PairingRequired catch (need) {
    if (!context.mounted) return false;
    final code = await askPairingCode(context, need.remote.name);
    if (code == null || code.isEmpty) return false;
    try {
      await action(code);
      return true;
    } on PairingRequired {
      if (context.mounted) showSnack(context, strings.wrongCode);
    } catch (error) {
      if (context.mounted) showSnack(context, '$error');
    }
  } catch (error) {
    if (context.mounted) showSnack(context, '$error');
  }
  return false;
}

Future<String?> askPairingCode(BuildContext context, String deviceName) async {
  final strings = AppScope.of(context).strings;
  final field = TextEditingController();
  final submitted = await showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text('${strings.pairingTitle} $deviceName'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            strings.enterCodeHint,
            style: const TextStyle(color: AppColors.muted, fontSize: 12.5),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: field,
            autofocus: true,
            keyboardType: TextInputType.number,
            maxLength: 6,
            textAlign: TextAlign.center,
            style: monoStyle(size: 22, color: AppColors.mint),
            decoration: const InputDecoration(
              counterText: '',
              hintText: '••••••',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(strings.cancel),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.of(dialogContext).pop(field.text.trim()),
          child: Text(strings.connect),
        ),
      ],
    ),
  );
  field.dispose();
  return submitted;
}

Future<void> shareReceivedFile(BuildContext context, ReceivedItem item) async {
  try {
    await SharePlus.instance.share(
      ShareParams(files: [XFile(item.path)], subject: item.name),
    );
  } catch (error) {
    if (context.mounted) showSnack(context, '$error');
  }
}

Future<void> copyText(BuildContext context, String value) async {
  final strings = AppScope.of(context).strings;
  await Clipboard.setData(ClipboardData(text: value));
  if (context.mounted) showSnack(context, strings.copied);
}
