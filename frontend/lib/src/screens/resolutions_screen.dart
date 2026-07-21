import 'package:flutter/material.dart';

import '../download/file_download.dart';
import '../session.dart';
import '../ui.dart';

class ResolutionsScreen extends StatefulWidget {
  const ResolutionsScreen({
    super.key,
    required this.session,
    this.autoOpenResolutionId,
    this.onAutoOpenHandled,
  });

  final AppSession session;
  final int? autoOpenResolutionId;
  final VoidCallback? onAutoOpenHandled;

  @override
  State<ResolutionsScreen> createState() => _ResolutionsScreenState();
}

class _ResolutionsScreenState extends State<ResolutionsScreen> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
    final resolutionId = widget.autoOpenResolutionId;
    if (resolutionId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        widget.onAutoOpenHandled?.call();
        _openResolutionById(resolutionId);
      });
    }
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
                        '${resolution['nbAvis']} ${context.l10n.t('avis')} - ${resolution['nbTravaux']} ${context.l10n.t('travaux')} - ${resolution['nbPointsNegatifs']} ${context.l10n.t('points mal notes')} - ${context.l10n.t('creee le')} ${formatDate(resolution['createdAt'])}',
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
    final resolutionId = int.tryParse('${resolution['id']}');
    if (resolutionId == null) return;
    await _openResolutionById(resolutionId);
  }

  Future<void> _openResolutionById(int resolutionId) async {
    _ResolutionDialogResult? result;
    do {
      final detailResponse = await widget.session.api.get(
        '/resolutions/$resolutionId',
      );
      final detail = Map<String, dynamic>.from(detailResponse['data'] as Map);
      if (!mounted) return;
      result = await showDialog<_ResolutionDialogResult>(
        context: context,
        builder: (context) =>
            _ResolutionDialog(session: widget.session, detail: detail),
      );
      if (!mounted) return;
      if (result != null) {
        showAppSnackBar(context, message: context.l10n.t(result.message));
      }
    } while (result != null);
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
    final pointsNegatifs = _asList(detail['pointsNegatifs']);
    final canGiveOpinion = _canGiveOpinion(session);
    final isDirectionMember = _isDirectionMember(session);
    final isAwaitingApproval = detail['statut'] == 'EN_ATTENTE';
    final isApproved = detail['statut'] == 'APPROUVEE';
    final currentUserId = int.tryParse('${session.user['id']}');
    final hasDirectionOpinion =
        currentUserId != null &&
        avis.any(
          (item) => int.tryParse('${item['auteurId']}') == currentUserId,
        );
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
                context.l10n.t('Rapport des points mal notes'),
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              if (pointsNegatifs.isEmpty)
                const EmptyPanel('Aucun point mal note')
              else
                for (final item in pointsNegatifs)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.report_problem_outlined),
                    title: Text('${item['section']} - ${item['critere']}'),
                    subtitle: Text(
                      '${context.l10n.t('Localisation')}: ${item['localisation'] ?? '-'}\n${context.l10n.t('Observation')}: ${item['commentaire'] ?? '-'}',
                    ),
                    trailing: Text(
                      '${item['valeur']}/${item['scoreMax']}',
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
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
        OutlinedButton.icon(
          onPressed: () => _downloadReport(context),
          icon: const Icon(Icons.picture_as_pdf_outlined),
          label: Text(context.l10n.t('Telecharger le rapport PDF')),
        ),
        if (canGiveOpinion)
          OutlinedButton.icon(
            onPressed: () => _addAvis(context),
            icon: const Icon(Icons.rate_review_outlined),
            label: Text(context.l10n.t('Avis')),
          ),
        if (isDirectionMember && isAwaitingApproval && hasDirectionOpinion)
          OutlinedButton.icon(
            onPressed: () => _approve(context),
            icon: const Icon(Icons.verified_outlined),
            label: Text(context.l10n.t('Approuver')),
          ),
        if (isDirectionMember && isApproved)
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
      builder: (context) {
        var saving = false;
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: Text(context.l10n.t('Ajouter un avis')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: contenu,
                  enabled: !saving,
                  minLines: 2,
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText: context.l10n.t('Avis'),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: points,
                  enabled: !saving,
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
                onPressed: saving ? null : () => Navigator.pop(context, false),
                child: Text(context.l10n.t('Annuler')),
              ),
              FilledButton.icon(
                onPressed: saving
                    ? null
                    : () async {
                        setDialogState(() => saving = true);
                        try {
                          await session.api.post(
                            '/resolutions/${detail['id']}/avis',
                            body: {
                              'contenu': contenu.text,
                              'pointsNegatifs': points.text,
                            },
                          );
                          if (context.mounted) {
                            Navigator.pop(context, true);
                          }
                        } catch (error) {
                          if (context.mounted) {
                            showAppSnackBar(
                              context,
                              message: error.toString(),
                              isError: true,
                            );
                          }
                        } finally {
                          if (context.mounted) {
                            setDialogState(() => saving = false);
                          }
                        }
                      },
                icon: saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(
                  saving
                      ? context.l10n.t('Enregistrement en cours')
                      : context.l10n.t('Enregistrer'),
                ),
              ),
            ],
          ),
        );
      },
    );
    contenu.dispose();
    points.dispose();
    if (saved == true && context.mounted) {
      Navigator.pop(context, const _ResolutionDialogResult('Avis enregistre'));
    }
  }

  Future<void> _downloadReport(BuildContext context) async {
    try {
      final bytes = await session.api.getBytes(
        '/resolutions/${detail['id']}/rapport.pdf',
      );
      downloadBytes(
        bytes: bytes,
        fileName: 'rapport-comite-resolution-${detail['id']}.pdf',
        mimeType: 'application/pdf',
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  Future<void> _approve(BuildContext context) async {
    try {
      await session.api.post('/resolutions/${detail['id']}/approuver');
      if (context.mounted) {
        Navigator.pop(
          context,
          const _ResolutionDialogResult('Resolution approuvee'),
        );
      }
    } catch (error) {
      if (context.mounted) {
        showAppSnackBar(context, message: error.toString(), isError: true);
      }
    }
  }

  Future<void> _createWork(BuildContext context) async {
    List<Map<String, dynamic>> responsables;
    try {
      final response = await session.api.get('/resolutions/responsables');
      responsables = _asList(response['data']);
    } catch (error) {
      if (context.mounted) {
        showAppSnackBar(context, message: error.toString(), isError: true);
      }
      return;
    }
    if (!context.mounted) return;
    if (responsables.isEmpty) {
      showAppSnackBar(
        context,
        message: context.l10n.t('Aucun responsable disponible'),
        isError: true,
      );
      return;
    }

    final description = TextEditingController();
    int? responsableId = int.tryParse('${responsables.first['id']}');
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) {
        var saving = false;
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: Text(context.l10n.t('Planifier un travail')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: description,
                  enabled: !saving,
                  minLines: 2,
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText: context.l10n.t('Description'),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: responsableId,
                  decoration: InputDecoration(
                    labelText: context.l10n.t('Responsable des travaux'),
                  ),
                  items: [
                    for (final responsable in responsables)
                      DropdownMenuItem(
                        value: int.tryParse('${responsable['id']}'),
                        child: Text(
                          '${responsable['nomComplet']} (${responsable['roleNom']})',
                        ),
                      ),
                  ],
                  onChanged: saving
                      ? null
                      : (value) => setDialogState(() => responsableId = value),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(context, false),
                child: Text(context.l10n.t('Annuler')),
              ),
              FilledButton.icon(
                onPressed: saving || responsableId == null
                    ? null
                    : () async {
                        setDialogState(() => saving = true);
                        try {
                          await session.api.post(
                            '/resolutions/${detail['id']}/travaux',
                            body: {
                              'description': description.text,
                              'responsableId': responsableId,
                            },
                          );
                          if (context.mounted) {
                            Navigator.pop(context, true);
                          }
                        } catch (error) {
                          if (context.mounted) {
                            showAppSnackBar(
                              context,
                              message: error.toString(),
                              isError: true,
                            );
                          }
                        } finally {
                          if (context.mounted) {
                            setDialogState(() => saving = false);
                          }
                        }
                      },
                icon: saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.add_task),
                label: Text(
                  saving
                      ? context.l10n.t('Enregistrement en cours')
                      : context.l10n.t('Creer'),
                ),
              ),
            ],
          ),
        );
      },
    );
    description.dispose();
    if (saved == true && context.mounted) {
      Navigator.pop(context, const _ResolutionDialogResult('Travail cree'));
    }
  }

  static bool _canGiveOpinion(AppSession session) {
    return session.hasRole('agent_administration') ||
        session.hasRole('agent_marketing') ||
        session.hasRole('membre_direction');
  }

  static bool _isDirectionMember(AppSession session) =>
      session.hasRole('membre_direction');

  static List<Map<String, dynamic>> _asList(Object? value) {
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }
}

class _ResolutionDialogResult {
  const _ResolutionDialogResult(this.message);

  final String message;
}
