import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../api_client.dart';
import '../session.dart';
import '../ui.dart';

const _configuredApiBaseUrl = String.fromEnvironment('API_BASE_URL');

String get _defaultApiBaseUrl {
  if (_configuredApiBaseUrl.isNotEmpty) return _configuredApiBaseUrl;
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    return 'http://10.0.2.2:4000/api';
  }
  return 'http://localhost:4000/api';
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.onAuthenticated});

  final ValueChanged<AppSession> onAuthenticated;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController(
    text: 'admin@Resolva.com',
  );
  final _passwordController = TextEditingController(text: 'admin123');
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final api = ApiClient(baseUrl: _defaultApiBaseUrl);
      final response = await api.login(
        email: _emailController.text,
        password: _passwordController.text,
      );
      final user = Map<String, dynamic>.from(response['user'] as Map);
      widget.onAuthenticated(AppSession(api: api, user: user));
    } catch (error) {
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFFFFF), Color(0xFFEAF2F8), Color(0xFFFBE7F2)],
          ),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 760;
                  final intro = _LoginIntro(compact: compact);
                  final form = _LoginForm(
                    formKey: _formKey,
                    emailController: _emailController,
                    passwordController: _passwordController,
                    loading: _loading,
                    error: _error,
                    onSubmit: _submit,
                  );

                  if (compact) {
                    return SingleChildScrollView(
                      child: Column(
                        children: [intro, const SizedBox(height: 18), form],
                      ),
                    );
                  }

                  return Row(
                    children: [
                      Expanded(child: intro),
                      const SizedBox(width: 24),
                      SizedBox(width: 420, child: form),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LoginIntro extends StatelessWidget {
  const _LoginIntro({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FincaLogo(showProductName: false),
        const SizedBox(height: 22),
        Text(
          context.l10n.t(
            'Monitoring, evaluation ponderee, comite de resolution et suivi des travaux correctifs.',
          ),
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: AppPalette.muted,
            height: 1.45,
          ),
        ),
        if (!compact) ...[
          const SizedBox(height: 26),
          const Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _FeaturePill(icon: Icons.rule, labelKey: 'RBAC temporel'),
              _FeaturePill(icon: Icons.speed, labelKey: 'Score automatique'),
              _FeaturePill(
                icon: Icons.task_alt,
                labelKey: 'Workflow correctif',
              ),
              _FeaturePill(icon: Icons.history, labelKey: 'Audit complet'),
            ],
          ),
        ],
      ],
    );
  }
}

class _FeaturePill extends StatelessWidget {
  const _FeaturePill({required this.icon, required this.labelKey});

  final IconData icon;
  final String labelKey;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppPalette.line),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: AppPalette.magenta),
            const SizedBox(width: 7),
            Text(context.l10n.t(labelKey)),
          ],
        ),
      ),
    );
  }
}

class _LoginForm extends StatefulWidget {
  const _LoginForm({
    required this.formKey,
    required this.emailController,
    required this.passwordController,
    required this.loading,
    required this.error,
    required this.onSubmit,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final bool loading;
  final String? error;
  final VoidCallback onSubmit;

  @override
  State<_LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<_LoginForm> {
  bool _passwordVisible = false;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(24),
      child: Form(
        key: widget.formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.l10n.t('Connexion'),
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const AppLanguageButton(),
              ],
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: widget.emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: context.l10n.t('Email'),
                prefixIcon: const Icon(Icons.mail_outline),
              ),
              validator: (value) => (value == null || !value.contains('@'))
                  ? context.l10n.t('Email invalide')
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: widget.passwordController,
              obscureText: !_passwordVisible,
              decoration: InputDecoration(
                labelText: context.l10n.t('Mot de passe'),
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  onPressed: () =>
                      setState(() => _passwordVisible = !_passwordVisible),
                  icon: Icon(
                    _passwordVisible ? Icons.visibility_off : Icons.visibility,
                  ),
                ),
              ),
              validator: (value) => (value == null || value.isEmpty)
                  ? context.l10n.t('Mot de passe requis')
                  : null,
              onFieldSubmitted: (_) =>
                  widget.loading ? null : widget.onSubmit(),
            ),
            if (widget.error != null) ...[
              const SizedBox(height: 12),
              Text(
                widget.error!,
                style: const TextStyle(
                  color: AppPalette.coral,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: widget.loading ? null : widget.onSubmit,
              icon: widget.loading
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.login),
              label: Text(context.l10n.t('Entrer')),
            ),
          ],
        ),
      ),
    );
  }
}
