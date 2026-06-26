import 'package:flutter/material.dart';

import '../session.dart';
import '../ui.dart';

class ResolutionsScreen extends StatefulWidget {
  const ResolutionsScreen({super.key, required this.session});

  final AppSession session;

  @override
  State<ResolutionsScreen> createState() => _ResolutionsScreenState();
}

class _ResolutionsScreenState extends State<ResolutionsScreen> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final response = await widget.session.api.get('/resolutions');
    return _asList(response['data']);
  }

  void _reload() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingPanel();
        }
        if (snapshot.hasError) {
          return ErrorPanel(error: snapshot.error!, onRetry: _reload);
        }
        final resolutions = snapshot.data ?? const [];
        return ListView(
          padding: const EdgeInsets.all(22),
          children: [
            SectionHeader(
              title: 'Resolutions du comite',
              action: IconButton(
                onPressed: _reload,
                icon: const Icon(Icons.refresh),
              ),
            ),
            if (resolutions.isEmpty)
              const AppCard(child: EmptyPanel('Aucune resolution'))
            else
              for (final resolution in resolutions)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: AppCard(
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.groups_2_outlined,
                        color: AppPalette.amber,
                      ),
                      title: Text(
                        '${resolution['agence']} - ${context.l10n.t('Score').toLowerCase()} ${formatScore(resolution['scoreTotal'])}',
                      ),
                      subtitle: Text(
                        '${resolution['nbAvis']} ${context.l10n.t('avis')} - ${resolution['nbTravaux']} ${context.l10n.t('travaux')} - ${context.l10n.t('creee le')} ${formatDate(resolution['createdAt'])}',
                      ),
                      trailing: StatusBadge(resolution['statut']?.toString()),
                      onTap: () => _openResolution(resolution),
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }

  Future<void> _openResolution(Map<String, dynamic> resolution) async {
    final detailResponse = await widget.session.api.get(
      '/resolutions/${resolution['id']}',
    );
    final detail = Map<String, dynamic>.from(detailResponse['data'] as Map);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) =>
          _ResolutionDialog(session: widget.session, detail: detail),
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

class _ResolutionDialog extends StatelessWidget {
  const _ResolutionDialog({required this.session, required this.detail});

  final AppSession session;
  final Map<String, dynamic> detail;

  @override
  Widget build(BuildContext context) {
    final avis = _asList(detail['avis']);
    final travaux = _asList(detail['travaux']);
    return AlertDialog(
      title: Text('${context.l10n.t('Resolution')} #${detail['id']}'),
      content: SizedBox(
        width: 780,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  StatusBadge(detail['statut']?.toString()),
                  Text(
                    '${context.l10n.t('Adoption')}: ${formatDate(detail['dateAdoption'])}',
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                '${detail['description']}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const Divider(height: 28),
              Text(
                context.l10n.t('Avis du comite'),
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              if (avis.isEmpty)
                const EmptyPanel('Aucun avis')
              else
                for (final item in avis)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.comment_outlined),
                    title: Text('${item['contenu']}'),
                    subtitle: Text(
                      '${item['auteur']} - ${item['pointsNegatifs'] ?? ''}',
                    ),
                  ),
              const Divider(height: 28),
              Text(
                context.l10n.t('Travaux planifies'),
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              if (travaux.isEmpty)
                const EmptyPanel('Aucun travail')
              else
                for (final item in travaux)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.construction_outlined),
                    title: Text('${item['description']}'),
                    subtitle: Text(
                      '${context.l10n.t('Responsable')}: ${item['responsable'] ?? '-'}',
                    ),
                    trailing: StatusBadge(item['statut']?.toString()),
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
        if (_isCommittee(session))
          OutlinedButton.icon(
            onPressed: () => _addAvis(context),
            icon: const Icon(Icons.rate_review_outlined),
            label: Text(context.l10n.t('Avis')),
          ),
        if (_isCommittee(session))
          OutlinedButton.icon(
            onPressed: () => _approve(context),
            icon: const Icon(Icons.verified_outlined),
            label: Text(context.l10n.t('Approuver')),
          ),
        if (_isCommittee(session))
          FilledButton.icon(
            onPressed: () => _createWork(context),
            icon: const Icon(Icons.add_task),
            label: Text(context.l10n.t('Travail')),
          ),
      ],
    );
  }

  Future<void> _addAvis(BuildContext context) async {
    final contenu = TextEditingController();
    final points = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.t('Ajouter un avis')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: contenu,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(labelText: context.l10n.t('Avis')),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: points,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: context.l10n.t('Points negatifs'),
              ),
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
                '/resolutions/${detail['id']}/avis',
                body: {'contenu': contenu.text, 'pointsNegatifs': points.text},
              );
              if (context.mounted) Navigator.pop(context, true);
            },
            child: Text(context.l10n.t('Enregistrer')),
          ),
        ],
      ),
    );
    contenu.dispose();
    points.dispose();
    if (saved == true && context.mounted) Navigator.pop(context);
  }

  Future<void> _approve(BuildContext context) async {
    await session.api.post('/resolutions/${detail['id']}/approuver');
    if (context.mounted) Navigator.pop(context);
  }

  Future<void> _createWork(BuildContext context) async {
    final description = TextEditingController();
    final responsable = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.t('Planifier un travail')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: description,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: context.l10n.t('Description'),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: responsable,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: context.l10n.t('ID responsable'),
              ),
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
                '/resolutions/${detail['id']}/travaux',
                body: {
                  'description': description.text,
                  'responsableId': int.parse(responsable.text),
                },
              );
              if (context.mounted) Navigator.pop(context, true);
            },
            child: Text(context.l10n.t('Creer')),
          ),
        ],
      ),
    );
    description.dispose();
    responsable.dispose();
    if (saved == true && context.mounted) Navigator.pop(context);
  }

  static bool _isCommittee(AppSession session) {
    return session.hasRole('admin_systeme') ||
        session.hasRole('agent_administration') ||
        session.hasRole('agent_marketing') ||
        session.hasRole('membre_direction');
  }

  static List<Map<String, dynamic>> _asList(Object? value) {
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }
}
