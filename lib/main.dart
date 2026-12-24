import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'config/app_constants.dart';
import 'config/app_theme.dart';
import 'screens/splash_screen.dart';
import 'widgets/ui.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  AppTheme.isDark =
      WidgetsBinding.instance.platformDispatcher.platformBrightness ==
      Brightness.dark;
  runApp(const RajgirMarathonApp());
}

class RajgirMarathonApp extends StatefulWidget {
  const RajgirMarathonApp({super.key});

  @override
  State<RajgirMarathonApp> createState() => _RajgirMarathonAppState();
}

class _RajgirMarathonAppState extends State<RajgirMarathonApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// The phone switched light/dark: update the tokens and repaint every screen in place
  /// (no state or navigation is lost).
  @override
  void didChangePlatformBrightness() {
    final dark =
        WidgetsBinding.instance.platformDispatcher.platformBrightness ==
        Brightness.dark;
    if (dark == AppTheme.isDark) return;
    AppTheme.isDark = dark;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      void mark(Element e) {
        e.markNeedsBuild();
        e.visitChildren(mark);
      }

      WidgetsBinding.instance.rootElement?.visitChildren(mark);
    });
  }

  @override
  Widget build(BuildContext context) {
    final dark = AppTheme.isDark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        statusBarBrightness: dark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: AppTheme.surfaceElevated,
        systemNavigationBarIconBrightness: dark
            ? Brightness.light
            : Brightness.dark,
      ),
      child: MaterialApp(
        title: AppConstants.appTitle,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        builder: (_, child) => AppFrame(child: child ?? const SizedBox()),
        home: const SplashScreen(),
      ),
    );
  }
}
