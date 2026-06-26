import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'src/screens/login_screen.dart';
import 'src/screens/shell_screen.dart';
import 'src/session.dart';
import 'src/ui.dart';

void main() {
  runApp(const QualiteAgenceApp());
}

class QualiteAgenceApp extends StatefulWidget {
  const QualiteAgenceApp({super.key});

  @override
  State<QualiteAgenceApp> createState() => _QualiteAgenceAppState();
}

class _QualiteAgenceAppState extends State<QualiteAgenceApp> {
  AppSession? _session;
  Locale _locale = const Locale('fr');

  void _openSession(AppSession session) {
    setState(() => _session = session);
  }

  void _setLocale(Locale locale) {
    if (_locale == locale) return;
    setState(() => _locale = locale);
  }

  Future<void> _logout() async {
    final session = _session;
    if (session != null) {
      try {
        await session.api.post('/auth/logout');
      } catch (_) {}
    }
    setState(() => _session = null);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppLocalizations.forLocale(_locale).t('Qualite Agence'),
      debugShowCheckedModeBanner: false,
      locale: _locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: buildAppTheme(),
      home: AppLanguageScope(
        locale: _locale,
        onLocaleChanged: _setLocale,
        child: _session == null
            ? LoginScreen(onAuthenticated: _openSession)
            : ShellScreen(session: _session!, onLogout: _logout),
      ),
    );
  }
}
