import 'package:flutter/material.dart';

import '../session.dart';
import '../ui.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key, required this.session});

  final AppSession session;

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  late Future<_AdminData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_AdminData> _load() async {
    final responses = await Future.wait([
      widget.session.api.get('/utilisateurs'),
      widget.session.api.get('/utilisateurs/roles'),
    ]);
    return _AdminData(
      users: _asList(responses[0]['data']),
      roles: _asList(responses[1]['data']),
    );
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_AdminData>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingPanel();
        }
        if (snapshot.hasError) {
          return ErrorPanel(error: snapshot.error!, onRetry: _reload);
        }
        final data = snapshot.data!;
        return ListView(
          padding: const EdgeInsets.all(22),
          children: [
            SectionHeader(
              title: 'Administration',
              action: Wrap(
                spacing: 8,
                children: [
                  IconButton(
                    onPressed: _reload,
                    icon: const Icon(Icons.refresh),
                  ),
                  FilledButton.icon(
                    onPressed: () => _createUser(data.roles),
                    icon: const Icon(Icons.person_add_alt),
                    label: Text(context.l10n.t('Utilisateur')),
                  ),
                ],
              ),
            ),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.t('Utilisateurs'),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Divider(height: 24),
                  if (data.users.isEmpty)
                    const EmptyPanel('Aucun utilisateur')
                  else
                    for (final user in data.users)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.person_outline),
                        title: Text('${user['prenom']} ${user['nom']}'),
                        subtitle: Text(
                          '${user['email']} - ${user['rolesActifs'] ?? context.l10n.t('aucun role actif')}',
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.manage_accounts_outlined),
                          onPressed: () => _openRoleHistory(user, data.roles),
                        ),
                      ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _createUser(List<Map<String, dynamic>> roles) async {
    final nom = TextEditingController();
    final postnom = TextEditingController();
    final prenom = TextEditingController();
    final contact = TextEditingController(text: '+243');
    final email = TextEditingController();
    final password = TextEditingController(text: 'Password123');
    int? roleId = roles.isNotEmpty
        ? int.tryParse('${roles.first['id']}')
        : null;

    final created = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.t('Nouvel utilisateur')),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: prenom,
                        decoration: InputDecoration(
                          labelText: context.l10n.t('Prenom'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: nom,
                        decoration: InputDecoration(
                          labelText: context.l10n.t('Nom'),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: postnom,
                  decoration: InputDecoration(
                    labelText: context.l10n.t('Postnom'),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: contact,
                  decoration: InputDecoration(
                    labelText: context.l10n.t('Contact'),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    labelText: context.l10n.t('Email'),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: password,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: context.l10n.t('Mot de passe initial'),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: roleId,
                  decoration: InputDecoration(
                    labelText: context.l10n.t('Role initial'),
                  ),
                  items: [
                    for (final role in roles)
                      DropdownMenuItem(
                        value: int.tryParse('${role['id']}'),
                        child: Text('${role['nom']}'),
                      ),
                  ],
                  onChanged: (value) => roleId = value,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.t('Annuler')),
          ),
          FilledButton(
            onPressed: () async {
              await widget.session.api.post(
                '/utilisateurs',
                body: {
                  'nom': nom.text,
                  'postnom': postnom.text,
                  'prenom': prenom.text,
                  'contact': contact.text,
                  'email': email.text,
                  'password': password.text,
                  'role': roleId == null
                      ? 'visualiseur'
                      : roles.firstWhere(
                          (role) => int.tryParse('${role['id']}') == roleId,
                        )['code'],
                  'roleIds': roleId == null ? [] : [roleId],
                },
              );
              if (context.mounted) Navigator.pop(context, true);
            },
            child: Text(context.l10n.t('Creer')),
          ),
        ],
      ),
    );

    for (final controller in [nom, postnom, prenom, contact, email, password]) {
      controller.dispose();
    }
    if (created == true) _reload();
  }

  Future<void> _openRoleHistory(
    Map<String, dynamic> user,
    List<Map<String, dynamic>> roles,
  ) async {
    final response = await widget.session.api.get(
      '/utilisateurs/${user['id']}/roles',
    );
    final history = _asList(response['data']);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => _RoleDialog(
        session: widget.session,
        user: user,
        roles: roles,
        history: history,
      ),
    );
    _reload();
  }

  static List<Map<String, dynamic>> _asList(Object? value) {
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }
}

class _RoleDialog extends StatelessWidget {
  const _RoleDialog({
    required this.session,
    required this.user,
    required this.roles,
    required this.history,
  });

  final AppSession session;
  final Map<String, dynamic> user;
  final List<Map<String, dynamic>> roles;
  final List<Map<String, dynamic>> history;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        '${context.l10n.t('Roles')} - ${user['prenom']} ${user['nom']}',
      ),
      content: SizedBox(
        width: 720,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (history.isEmpty)
                const EmptyPanel('Aucune attribution')
              else
                for (final item in history)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      item['estActif'] == true
                          ? Icons.check_circle_outline
                          : Icons.remove_circle_outline,
                      color: item['estActif'] == true
                          ? AppPalette.teal
                          : AppPalette.muted,
                    ),
                    title: Text('${item['nom']}'),
                    subtitle: Text(
                      '${formatDate(item['dateDebut'])} -> ${formatDate(item['dateFin'])}\n${item['motif'] ?? ''}',
                    ),
                    trailing: item['estActif'] == true
                        ? IconButton(
                            icon: const Icon(Icons.block),
                            onPressed: () => _revoke(context, item),
                          )
                        : null,
                  ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.l10n.t('Fermer')),
        ),
        FilledButton.icon(
          onPressed: () => _assign(context),
          icon: const Icon(Icons.add),
          label: Text(context.l10n.t('Attribuer')),
        ),
      ],
    );
  }

  Future<void> _assign(BuildContext context) async {
    int? roleId = roles.isNotEmpty
        ? int.tryParse('${roles.first['id']}')
        : null;
    var motif = '';
    final assigned = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.t('Attribuer un role')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<int>(
              initialValue: roleId,
              decoration: InputDecoration(labelText: context.l10n.t('Role')),
              items: [
                for (final role in roles)
                  DropdownMenuItem(
                    value: int.tryParse('${role['id']}'),
                    child: Text('${role['nom']}'),
                  ),
              ],
              onChanged: (value) => roleId = value,
            ),
            const SizedBox(height: 12),
            TextField(
              decoration: InputDecoration(labelText: context.l10n.t('Motif')),
              onChanged: (value) => motif = value,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.t('Annuler')),
          ),
          FilledButton(
            onPressed: () async {
              await session.api.post(
                '/utilisateurs/${user['id']}/roles',
                body: {'roleId': roleId, 'motif': motif},
              );
              if (context.mounted) Navigator.pop(context, true);
            },
            child: Text(context.l10n.t('Attribuer')),
          ),
        ],
      ),
    );
    if (assigned == true && context.mounted) Navigator.pop(context);
  }

  Future<void> _revoke(
    BuildContext context,
    Map<String, dynamic> attribution,
  ) async {
    await session.api.post(
      '/utilisateurs/${user['id']}/roles/${attribution['id']}/revoquer',
    );
    if (context.mounted) Navigator.pop(context);
  }
}

class _AdminData {
  const _AdminData({required this.users, required this.roles});

  final List<Map<String, dynamic>> users;
  final List<Map<String, dynamic>> roles;
}
