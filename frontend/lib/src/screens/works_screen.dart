import 'dart:typed_data';
import 'package:flutter/material.dart';

import '../download/image_picker.dart';
import '../session.dart';
import '../ui.dart';

class WorksScreen extends StatefulWidget {
  const WorksScreen({super.key, required this.session});

  final AppSession session;

  @override
  State<WorksScreen> createState() => _WorksScreenState();
}

class _WorksScreenState extends State<WorksScreen> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final response = await widget.session.api.get('/travaux');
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
        final works = snapshot.data ?? const [];
        return ListView(
          padding: const EdgeInsets.all(22),
          children: [
            SectionHeader(
              title: 'Travaux correctifs',
              action: IconButton(
                onPressed: _reload,
                icon: const Icon(Icons.refresh),
              ),
            ),
            if (works.isEmpty)
              const AppCard(child: EmptyPanel('Aucun travail'))
            else
              for (final work in works)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: AppCard(
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.construction_outlined,
                        color: AppPalette.forest,
                      ),
                      title: Text('${work['description']}'),
                      subtitle: Text(
                        '${work['agence']} - ${context.l10n.t('Responsable').toLowerCase()} ${work['responsable']} - ${context.l10n.t('Echeance').toLowerCase()} ${formatDate(work['dateEcheance'])}',
                      ),
                      trailing: StatusBadge(work['statut']?.toString()),
                      onTap: () => _openWork(work),
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }

  Future<void> _openWork(Map<String, dynamic> work) async {
    final workId = int.tryParse('${work['id']}');
    if (workId == null) return;

    _WorkDialogResult? result;
    do {
      final response = await widget.session.api.get('/travaux/$workId');
      final detail = Map<String, dynamic>.from(response['data'] as Map);
      if (!mounted) return;
      result = await showDialog<_WorkDialogResult>(
        context: context,
        builder: (context) =>
            _WorkDialog(session: widget.session, detail: detail),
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

class _WorkDialog extends StatelessWidget {
  const _WorkDialog({required this.session, required this.detail});

  final AppSession session;
  final Map<String, dynamic> detail;

  @override
  Widget build(BuildContext context) {
    final preuves = _asList(detail['preuves']);
    final validation = detail['validation'];
    return AlertDialog(
      title: Text('${context.l10n.t('Travail')} #${detail['id']}'),
      content: SizedBox(
        width: 760,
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
                    '${context.l10n.t('Responsable')}: ${detail['responsable']}',
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                '${detail['description']}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              if (detail['commentaireAvancement'] != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text('${detail['commentaireAvancement']}'),
                ),
              const Divider(height: 28),
              Text(
                context.l10n.t('Preuves'),
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              if (preuves.isEmpty)
                const EmptyPanel('Aucune preuve')
              else
                for (final proof in preuves)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: _isImage(proof['cheminFichier']?.toString(), proof['typeFichier']?.toString())
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: Image.network(
                              '${session.api.baseUrl}${proof['cheminFichier']}',
                              width: 48,
                              height: 48,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) => const Icon(Icons.broken_image_outlined),
                            ),
                          )
                        : const Icon(Icons.attach_file),
                    title: Text('${proof['cheminFichier']}'),
                    subtitle: Text(
                      '${proof['description'] ?? ''} - ${formatDate(proof['dateUpload'])}',
                    ),
                    onTap: _isImage(proof['cheminFichier']?.toString(), proof['typeFichier']?.toString())
                        ? () {
                            showDialog(
                              context: context,
                              builder: (context) => Dialog(
                                child: InkWell(
                                  onTap: () => Navigator.pop(context),
                                  child: Image.network(
                                    '${session.api.baseUrl}${proof['cheminFichier']}',
                                    fit: BoxFit.contain,
                                  ),
                                ),
                              ),
                            );
                          }
                        : null,
                  ),
              const Divider(height: 28),
              Text(
                context.l10n.t('Validation finale'),
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              if (validation is Map)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.verified_outlined,
                    color: AppPalette.teal,
                  ),
                  title: Text(
                    '${validation['remarqueFinale'] ?? context.l10n.t('Valide')}',
                  ),
                  subtitle: Text(
                    '${validation['valideur']} - ${formatDate(validation['dateValidation'])}',
                  ),
                )
              else
                const EmptyPanel('Non valide'),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.l10n.t('Fermer')),
        ),
        if (session.can('Travail', 'update'))
          OutlinedButton.icon(
            onPressed: () => _update(context),
            icon: const Icon(Icons.edit_note),
            label: Text(context.l10n.t('Mettre a jour')),
          ),
        if (session.can('Preuve', 'create'))
          OutlinedButton.icon(
            onPressed: () => _addProof(context),
            icon: const Icon(Icons.attach_file),
            label: Text(context.l10n.t('Preuves')),
          ),
        if (session.hasRole('chef_agence') ||
            session.hasRole('comptable') ||
            session.hasRole('admin_systeme'))
          FilledButton.icon(
            onPressed: () => _validate(context),
            icon: const Icon(Icons.verified),
            label: Text(context.l10n.t('Valider')),
          ),
      ],
    );
  }

  Future<void> _update(BuildContext context) async {
    final comment = TextEditingController(
      text: detail['commentaireAvancement']?.toString() ?? '',
    );
    String status = detail['statut']?.toString() ?? 'EN_ATTENTE';
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.t('Mettre a jour le travail')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: status,
              decoration: InputDecoration(labelText: context.l10n.t('Statut')),
              items: [
                DropdownMenuItem(
                  value: 'EN_ATTENTE',
                  child: Text(context.l10n.t('En attente')),
                ),
                DropdownMenuItem(
                  value: 'EN_COURS',
                  child: Text(context.l10n.t('En cours')),
                ),
                DropdownMenuItem(
                  value: 'TERMINE',
                  child: Text(context.l10n.t('Termine')),
                ),
              ],
              onChanged: (value) => status = value ?? status,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: comment,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: context.l10n.t('Commentaire d\'avancement'),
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
              await session.api.patch(
                '/travaux/${detail['id']}',
                body: {'statut': status, 'commentaireAvancement': comment.text},
              );
              if (context.mounted) Navigator.pop(context, true);
            },
            child: Text(context.l10n.t('Enregistrer')),
          ),
        ],
      ),
    );
    comment.dispose();
    if (saved == true && context.mounted) {
      Navigator.pop(context, const _WorkDialogResult('Travail mis a jour'));
    }
  }

  Future<void> _addProof(BuildContext context) async {
    final path = TextEditingController();
    final description = TextEditingController();
    Uint8List? pickedBytes;
    String pickedFileName = '';

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(context.l10n.t('Ajouter une preuve / photo')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (pickedBytes != null) ...[
                Container(
                  height: 120,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    border: Border.all(color: AppPalette.line),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(
                      pickedBytes!,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${context.l10n.t('Fichier')} : $pickedFileName',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 12),
              ],
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: path,
                      decoration: InputDecoration(
                        labelText: context.l10n.t('Chemin ou URL du fichier'),
                        enabled: pickedBytes == null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () {
                      pickImage((bytes, name) {
                        setDialogState(() {
                          pickedBytes = bytes;
                          pickedFileName = name;
                          path.text = '';
                        });
                      });
                    },
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text(context.l10n.t('Joindre photo')),
                  ),
                ],
              ),
              if (pickedBytes != null)
                TextButton(
                  onPressed: () => setDialogState(() {
                    pickedBytes = null;
                    pickedFileName = '';
                  }),
                  child: Text(context.l10n.t('Effacer la photo')),
                ),
              const SizedBox(height: 12),
              TextField(
                controller: description,
                decoration: InputDecoration(
                  labelText: context.l10n.t('Description'),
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
                try {
                  if (pickedBytes != null) {
                    await session.api.postMultipart(
                      '/travaux/${detail['id']}/preuves',
                      bytes: pickedBytes!,
                      filename: pickedFileName,
                      fieldName: 'fichier',
                      fields: {
                        'description': description.text,
                        'typeFichier': 'image/jpeg',
                      },
                    );
                  } else {
                    await session.api.post(
                      '/travaux/${detail['id']}/preuves',
                      body: {
                        'cheminFichier': path.text,
                        'typeFichier': 'document',
                        'description': description.text,
                      },
                    );
                  }
                  if (context.mounted) Navigator.pop(context, true);
                } catch (err) {
                  if (context.mounted) {
                    showAppSnackBar(context, message: err.toString(), isError: true);
                  }
                }
              },
              child: Text(context.l10n.t('Ajouter')),
            ),
          ],
        ),
      ),
    );
    path.dispose();
    description.dispose();
    if (saved == true && context.mounted) {
      Navigator.pop(context, const _WorkDialogResult('Preuve ajoutee'));
    }
  }

  Future<void> _validate(BuildContext context) async {
    final remark = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.t('Validation finale')),
        content: TextField(
          controller: remark,
          minLines: 2,
          maxLines: 4,
          decoration: InputDecoration(
            labelText: context.l10n.t('Remarque finale'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.t('Annuler')),
          ),
          FilledButton(
            onPressed: () async {
              await session.api.post(
                '/travaux/${detail['id']}/validation',
                body: {'remarqueFinale': remark.text},
              );
              if (context.mounted) Navigator.pop(context, true);
            },
            child: Text(context.l10n.t('Valider')),
          ),
        ],
      ),
    );
    remark.dispose();
    if (saved == true && context.mounted) {
      Navigator.pop(context, const _WorkDialogResult('Travail valide'));
    }
  }

  static List<Map<String, dynamic>> _asList(Object? value) {
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  static bool _isImage(String? path, String? type) {
    if (path == null) return false;
    final p = path.toLowerCase();
    final t = type?.toLowerCase() ?? '';
    return t.startsWith('image/') ||
        p.endsWith('.jpg') ||
        p.endsWith('.jpeg') ||
        p.endsWith('.png') ||
        p.endsWith('.gif') ||
        p.endsWith('.webp');
  }
}

class _WorkDialogResult {
  const _WorkDialogResult(this.message);

  final String message;
}
