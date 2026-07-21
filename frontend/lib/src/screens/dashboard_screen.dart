import 'package:flutter/material.dart';

import '../session.dart';
import '../ui.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.session});

  final AppSession session;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.session.api.get('/dashboard');
  }

  void _reload() =>
      setState(() => _future = widget.session.api.get('/dashboard'));

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingPanel();
        }
        if (snapshot.hasError) {
          return ErrorPanel(error: snapshot.error!, onRetry: _reload);
        }
        final data = snapshot.data ?? {};
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView(
            padding: const EdgeInsets.all(22),
            children: [
              SectionHeader(
                title: 'Vue d\'ensemble',
                action: IconButton(
                  onPressed: _reload,
                  icon: const Icon(Icons.refresh),
                ),
              ),
              LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth > 900
                      ? (constraints.maxWidth - 36) / 4
                      : (constraints.maxWidth - 12) / 2;
                  final stats = Map<String, dynamic>.from(
                    data['stats'] as Map? ?? {},
                  );
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      SizedBox(
                        width: width,
                        child: StatTile(
                          label: 'Agences',
                          value: stats['agences'],
                          icon: Icons.apartment,
                          color: AppPalette.teal,
                        ),
                      ),
                      SizedBox(
                        width: width,
                        child: StatTile(
                          label: 'Evaluations',
                          value: stats['evaluations'],
                          icon: Icons.assignment,
                          color: AppPalette.forest,
                        ),
                      ),
                      SizedBox(
                        width: width,
                        child: StatTile(
                          label: 'Resolutions',
                          value: stats['resolutionsOuvertes'],
                          icon: Icons.how_to_vote,
                          color: AppPalette.amber,
                        ),
                      ),
                      SizedBox(
                        width: width,
                        child: StatTile(
                          label: 'Travaux ouverts',
                          value: stats['travauxOuverts'],
                          icon: Icons.handyman,
                          color: AppPalette.coral,
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),
              _TwoColumns(
                left: _DataList(
                  title: 'Dernieres evaluations',
                  rows: _asList(data['evaluations']),
                  rowBuilder: _evaluationRow,
                ),
                right: _DataList(
                  title: 'Classement agences',
                  rows: _asList(data['rankings']),
                  rowBuilder: _rankingRow,
                ),
              ),
              const SizedBox(height: 18),
              _DataList(
                title: 'Travaux a suivre',
                rows: _asList(data['works']),
                rowBuilder: _workRow,
              ),
            ],
          ),
        );
      },
    );
  }

  static List<Map<String, dynamic>> _asList(Object? value) {
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  static Widget _evaluationRow(BuildContext context, Map<String, dynamic> row) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.fact_check_outlined),
      title: Text('${row['agence']}'),
      subtitle: Text(
        '${context.l10n.t('Derniere evaluation')}: ${formatDate(row['createdAt'] ?? row['created_at'])}',
      ),
      trailing: Wrap(
        spacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            '${context.l10n.t('Score')}: ${formatScore(row['score'])}',
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
          StatusBadge(row['statut']?.toString()),
        ],
      ),
    );
  }

  static Widget _rankingRow(BuildContext context, Map<String, dynamic> row) {
    final location = [
      row['ville'],
      row['commune'],
    ].where((item) => item != null && item.toString().isNotEmpty).join(' - ');
    final strings = context.l10n;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.leaderboard_outlined),
      title: Text('${row['nom']}'),
      subtitle: Text(
        location.isEmpty
            ? '${strings.t('Code')} ${row['code']} - ${strings.t('Derniere evaluation')}: ${formatDate(row['derniereEvaluation'])}'
            : '${strings.t('Code')} ${row['code']} - $location - ${strings.t('Derniere evaluation')}: ${formatDate(row['derniereEvaluation'])}',
      ),
      trailing: Wrap(
        spacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            '${strings.t('Score')}: ${formatScore(row['dernierScore'] ?? row['meilleurScore'])}',
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
          StatusBadge(row['dernierStatut']?.toString()),
        ],
      ),
    );
  }

  static Widget _workRow(BuildContext context, Map<String, dynamic> row) {
    final strings = context.l10n;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.construction_outlined),
      title: Text('${row['description']}'),
      subtitle: Text(
        '${strings.t('Responsable')}: ${row['responsable'] ?? '-'} - ${strings.t('Echeance')} ${formatDate(row['dateEcheance'])}',
      ),
      trailing: StatusBadge(row['statut']?.toString()),
    );
  }
}

class _TwoColumns extends StatelessWidget {
  const _TwoColumns({required this.left, required this.right});

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 820) {
          return Column(children: [left, const SizedBox(height: 18), right]);
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: left),
            const SizedBox(width: 18),
            Expanded(child: right),
          ],
        );
      },
    );
  }
}

class _DataList extends StatelessWidget {
  const _DataList({
    required this.title,
    required this.rows,
    required this.rowBuilder,
  });

  final String title;
  final List<Map<String, dynamic>> rows;
  final Widget Function(BuildContext, Map<String, dynamic>) rowBuilder;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.t(title),
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const Divider(height: 24),
          if (rows.isEmpty)
            const EmptyPanel('Aucune donnee')
          else
            for (final row in rows) rowBuilder(context, row),
        ],
      ),
    );
  }
}
