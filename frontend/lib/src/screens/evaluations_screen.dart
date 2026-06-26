import 'package:flutter/material.dart';

import '../session.dart';
import '../ui.dart';

class EvaluationsScreen extends StatefulWidget {
  const EvaluationsScreen({super.key, required this.session});

  final AppSession session;

  @override
  State<EvaluationsScreen> createState() => _EvaluationsScreenState();
}

class _EvaluationsScreenState extends State<EvaluationsScreen> {
  late Future<_EvaluationData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_EvaluationData> _load() async {
    final responses = await Future.wait([
      widget.session.api.get('/evaluations'),
      widget.session.api.get('/agences'),
      widget.session.api.get('/criteres'),
    ]);
    return _EvaluationData(
      evaluations: _asList(responses[0]['data']),
      agences: _asList(responses[1]['data']),
      criteres: _asList(responses[2]['data']),
    );
  }

  void _reload() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_EvaluationData>(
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
              title: 'Evaluations',
              action: Wrap(
                spacing: 8,
                children: [
                  IconButton(
                    onPressed: _reload,
                    icon: const Icon(Icons.refresh),
                  ),
                  if (widget.session.can('Evaluation', 'create'))
                    FilledButton.icon(
                      onPressed: () => _createEvaluation(data.agences),
                      icon: const Icon(Icons.add),
                      label: Text(context.l10n.t('Nouvelle')),
                    ),
                ],
              ),
            ),
            if (data.evaluations.isEmpty)
              const AppCard(child: EmptyPanel('Aucune evaluation'))
            else
              for (final evaluation in data.evaluations)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: AppCard(
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.fact_check_outlined,
                        color: AppPalette.teal,
                      ),
                      title: Text(
                        '${evaluation['agence']} (${evaluation['codeAgence']})',
                      ),
                      subtitle: Text(
                        '${evaluation['notesSaisies']} ${context.l10n.t('items')} - ${_locationText(context, evaluation)} - ${context.l10n.t('creee le')} ${formatDate(evaluation['createdAt'])}',
                      ),
                      trailing: Wrap(
                        spacing: 12,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            formatScore(evaluation['scoreTotal']),
                            style: const TextStyle(fontWeight: FontWeight.w900),
                          ),
                          StatusBadge(evaluation['statut']?.toString()),
                        ],
                      ),
                      onTap: () => _openEvaluation(evaluation, data.criteres),
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }

  Future<void> _createEvaluation(List<Map<String, dynamic>> agences) async {
    int? agenceId = agences.isNotEmpty
        ? int.tryParse('${agences.first['id']}')
        : null;
    final created = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.t('Nouvelle evaluation')),
        content: DropdownButtonFormField<int>(
          initialValue: agenceId,
          items: [
            for (final agence in agences)
              DropdownMenuItem(
                value: int.tryParse('${agence['id']}'),
                child: Text('${agence['nom']} (${agence['code']})'),
              ),
          ],
          onChanged: (value) => agenceId = value,
          decoration: InputDecoration(labelText: context.l10n.t('Agence')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.t('Annuler')),
          ),
          FilledButton(
            onPressed: () async {
              if (agenceId == null) return;
              await widget.session.api.post(
                '/evaluations',
                body: {'agenceId': agenceId},
              );
              if (context.mounted) Navigator.pop(context, true);
            },
            child: Text(context.l10n.t('Creer')),
          ),
        ],
      ),
    );
    if (created == true) _reload();
  }

  Future<void> _openEvaluation(
    Map<String, dynamic> evaluation,
    List<Map<String, dynamic>> criteres,
  ) async {
    final detailResponse = await widget.session.api.get(
      '/evaluations/${evaluation['id']}',
    );
    final detail = Map<String, dynamic>.from(detailResponse['data'] as Map);
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (context) => _EvaluationDialog(
        session: widget.session,
        detail: detail,
        criteres: criteres,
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

  static String _locationText(
    BuildContext context,
    Map<String, dynamic> value,
  ) {
    final parts = [value['ville'], value['commune']]
        .where((item) => item != null && item.toString().trim().isNotEmpty)
        .join(' - ');
    return parts.isEmpty
        ? context.l10n.t('localisation non renseignee')
        : parts;
  }
}

class _EvaluationDialog extends StatefulWidget {
  const _EvaluationDialog({
    required this.session,
    required this.detail,
    required this.criteres,
  });

  final AppSession session;
  final Map<String, dynamic> detail;
  final List<Map<String, dynamic>> criteres;

  @override
  State<_EvaluationDialog> createState() => _EvaluationDialogState();
}

class _EvaluationDialogState extends State<_EvaluationDialog> {
  final Map<int, int?> _states = {};
  final Map<int, TextEditingController> _comments = {};
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final notes = <int, Map<String, dynamic>>{};
    for (final note in _asList(widget.detail['notes'])) {
      final id = int.tryParse('${note['critereId']}');
      if (id != null) notes[id] = note;
    }
    for (final critere in widget.criteres) {
      final id = int.tryParse('${critere['id']}');
      if (id == null) continue;
      final note = notes[id];
      _states[id] = note == null
          ? null
          : int.tryParse('${note['valeur']}'.split('.').first);
      _comments[id] = TextEditingController(
        text: note?['commentaire']?.toString() ?? '',
      );
    }
  }

  @override
  void dispose() {
    for (final controller in _comments.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save({required bool close}) async {
    setState(() => _saving = true);
    try {
      for (final critere in widget.criteres) {
        final id = int.tryParse('${critere['id']}');
        if (id == null) continue;
        final state = _states[id];
        if (state == null) continue;
        await widget.session.api.post(
          '/evaluations/${widget.detail['id']}/notes',
          body: {
            'critereId': id,
            'valeur': state,
            'commentaire': _comments[id]?.text.trim(),
          },
        );
      }
      if (close) {
        await widget.session.api.post(
          '/evaluations/${widget.detail['id']}/cloturer',
        );
      }
      if (mounted) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final closed = [
      'CLOTUREE',
      'CLOTUREE_BONNE',
      'ARCHIVEE',
      'TERMINEE',
    ].contains(widget.detail['statut']);
    final grouped = _groupCriteria(widget.criteres);
    return AlertDialog(
      title: Text('${context.l10n.t('Evaluation')} ${widget.detail['agence']}'),
      content: SizedBox(
        width: 920,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  StatusBadge(widget.detail['statut']?.toString()),
                  Text(
                    '${context.l10n.t('Score')}: ${formatScore(widget.detail['scoreTotal'])}',
                  ),
                  Text(_agencyLocation(context, widget.detail)),
                ],
              ),
              const SizedBox(height: 16),
              for (final entry in grouped.entries)
                _SectionTable(
                  section: entry.key,
                  criteres: entry.value,
                  states: _states,
                  comments: _comments,
                  closed: closed,
                  onChanged: () => setState(() {}),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: Text(context.l10n.t('Fermer')),
        ),
        if (!closed && widget.session.can('Note', 'create'))
          OutlinedButton.icon(
            onPressed: _saving ? null : () => _save(close: false),
            icon: const Icon(Icons.save_outlined),
            label: Text(context.l10n.t('Enregistrer')),
          ),
        if (!closed && widget.session.can('Evaluation', 'close'))
          FilledButton.icon(
            onPressed: _saving ? null : () => _save(close: true),
            icon: const Icon(Icons.calculate_outlined),
            label: Text(context.l10n.t('Calculer et cloturer')),
          ),
      ],
    );
  }

  static List<Map<String, dynamic>> _asList(Object? value) {
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  static Map<String, List<Map<String, dynamic>>> _groupCriteria(
    List<Map<String, dynamic>> criteres,
  ) {
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final critere in criteres) {
      final section = critere['section']?.toString() ?? 'AUTRE';
      grouped.putIfAbsent(section, () => []).add(critere);
    }
    return grouped;
  }

  static String _agencyLocation(
    BuildContext context,
    Map<String, dynamic> detail,
  ) {
    final parts =
        [
              detail['province'],
              detail['ville'],
              detail['commune'],
              detail['quartier'],
            ]
            .where((item) => item != null && item.toString().trim().isNotEmpty)
            .join(' - ');
    return parts.isEmpty ? context.l10n.t('Agence sans localisation') : parts;
  }
}

class _SectionTable extends StatelessWidget {
  const _SectionTable({
    required this.section,
    required this.criteres,
    required this.states,
    required this.comments,
    required this.closed,
    required this.onChanged,
  });

  final String section;
  final List<Map<String, dynamic>> criteres;
  final Map<int, int?> states;
  final Map<int, TextEditingController> comments;
  final bool closed;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: AppCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              section,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 10),
            for (final critere in criteres)
              _EvaluationItemRow(
                critere: critere,
                states: states,
                comments: comments,
                closed: closed,
                onChanged: onChanged,
              ),
          ],
        ),
      ),
    );
  }
}

class _EvaluationItemRow extends StatelessWidget {
  const _EvaluationItemRow({
    required this.critere,
    required this.states,
    required this.comments,
    required this.closed,
    required this.onChanged,
  });

  final Map<String, dynamic> critere;
  final Map<int, int?> states;
  final Map<int, TextEditingController> comments;
  final bool closed;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final id = int.tryParse('${critere['id']}');
    final state = id == null ? null : states[id];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 760;
          final item = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${critere['libelle']}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 3),
              Text(
                '${context.l10n.t('Localisation')}: ${critere['localisation'] ?? '-'}',
                style: const TextStyle(color: AppPalette.muted, fontSize: 12),
              ),
            ],
          );
          final stateField = DropdownButtonFormField<int>(
            initialValue: state,
            decoration: InputDecoration(labelText: context.l10n.t('Etat')),
            items: [
              DropdownMenuItem(
                value: 2,
                child: Text('2 - ${context.l10n.t('Bon')}'),
              ),
              DropdownMenuItem(
                value: 1,
                child: Text('1 - ${context.l10n.t('Moyen')}'),
              ),
              DropdownMenuItem(
                value: 0,
                child: Text('0 - ${context.l10n.t('Mauvais')}'),
              ),
            ],
            onChanged: closed || id == null
                ? null
                : (value) {
                    states[id] = value;
                    onChanged();
                  },
          );
          final score = state == null
              ? '-'
              : '$state/${critere['scoreMax'] ?? 2}';
          final observation = TextField(
            controller: id == null ? null : comments[id],
            enabled: !closed,
            decoration: InputDecoration(
              labelText: context.l10n.t('Observation'),
            ),
          );

          if (compact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                item,
                const SizedBox(height: 8),
                stateField,
                const SizedBox(height: 8),
                Text('${context.l10n.t('Score')}: $score'),
                const SizedBox(height: 8),
                observation,
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: item),
              const SizedBox(width: 10),
              SizedBox(width: 140, child: stateField),
              const SizedBox(width: 10),
              SizedBox(
                width: 90,
                child: Padding(
                  padding: const EdgeInsets.only(top: 18),
                  child: Text(
                    score,
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(flex: 3, child: observation),
            ],
          );
        },
      ),
    );
  }
}

class _EvaluationData {
  const _EvaluationData({
    required this.evaluations,
    required this.agences,
    required this.criteres,
  });

  final List<Map<String, dynamic>> evaluations;
  final List<Map<String, dynamic>> agences;
  final List<Map<String, dynamic>> criteres;
}
