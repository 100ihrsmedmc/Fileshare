import 'package:material_ui/material_ui.dart';

import 'core/theme.dart';
import 'state/controller.dart';
import 'ui/cable_page.dart';
import 'ui/history_page.dart';
import 'ui/receive_page.dart';
import 'ui/send_page.dart';
import 'ui/settings_page.dart';
import 'ui/usb_page.dart';
import 'ui/widgets.dart';

class FileshareApp extends StatelessWidget {
  const FileshareApp({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      controller: controller,
      child: Builder(
        builder: (context) {
          final strings = AppScope.of(context).strings;
          return MaterialApp(
            title: 'Fileshare',
            debugShowCheckedModeBanner: false,
            theme: buildTheme(),
            locale: Locale(strings.localeCode),
            supportedLocales: const [Locale('en'), Locale('ar')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: const RootScaffold(),
          );
        },
      ),
    );
  }
}

class RootScaffold extends StatefulWidget {
  const RootScaffold({super.key});

  @override
  State<RootScaffold> createState() => _RootScaffoldState();
}

class _RootScaffoldState extends State<RootScaffold> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final strings = AppScope.of(context).strings;
    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          const Positioned.fill(child: _Backdrop()),
          IndexedStack(
            index: _index,
            children: const [
              CablePage(),
              UsbPage(),
              SendPage(),
              ReceivePage(),
              HistoryPage(),
              SettingsPage(),
            ],
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (value) => setState(() => _index = value),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.cable),
            label: strings.tabCable,
          ),
          NavigationDestination(
            icon: const Icon(Icons.usb),
            label: strings.tabUsb,
          ),
          NavigationDestination(
            icon: const Icon(Icons.near_me_outlined),
            selectedIcon: const Icon(Icons.near_me),
            label: strings.tabSend,
          ),
          NavigationDestination(
            icon: const Icon(Icons.download_outlined),
            selectedIcon: const Icon(Icons.download),
            label: strings.tabReceive,
          ),
          NavigationDestination(
            icon: const Icon(Icons.history_outlined),
            selectedIcon: const Icon(Icons.history),
            label: strings.tabHistory,
          ),
          NavigationDestination(
            icon: const Icon(Icons.tune_outlined),
            selectedIcon: const Icon(Icons.tune),
            label: strings.tabSettings,
          ),
        ],
      ),
    );
  }
}

class _Backdrop extends StatelessWidget {
  const _Backdrop();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.bg,
        gradient: RadialGradient(
          center: Alignment(-0.85, -1.1),
          radius: 1.25,
          colors: [Color(0x223DDC97), Color(0x00070A0F)],
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(1.05, -0.35),
            radius: 0.95,
            colors: [
              AppColors.violet.withValues(alpha: 0.10),
              const Color(0x00070A0F),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shared header used by every tab.
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        gradient: AppColors.sendGradient,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.swap_horiz_rounded,
                        size: 17,
                        color: Color(0xFF04170F),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                        ),
                      ),
                    ),
                  ],
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle!,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
