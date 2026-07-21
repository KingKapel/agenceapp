import 'package:flutter/material.dart';

import '../download/image_picker.dart';
import '../session.dart';
import '../ui.dart';

class AgenciesScreen extends StatefulWidget {
  const AgenciesScreen({super.key, required this.session});

  final AppSession session;

  @override
  State<AgenciesScreen> createState() => _AgenciesScreenState();
}

class _AgenciesScreenState extends State<AgenciesScreen> {
  late Future<List<Map<String, dynamic>>> _future;
  List<Map<String, dynamic>> _agences = const [];

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final response = await widget.session.api.get('/agences');
    _agences = _asList(response['data']);
    return _agences;
  }

  void _reload() => setState(() => _future = _load());

  Future<void> _syncAfterSave() async {
    try {
      final agences = await _load();
      if (mounted) setState(() => _future = Future.value(agences));
    } catch (_) {}
  }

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
        final agences = snapshot.data ?? const [];
        return ListView(
          padding: const EdgeInsets.all(22),
          children: [
            SectionHeader(
              title: 'Agences et localisation',
              action: Wrap(
                spacing: 8,
                children: [
                  IconButton(
                    onPressed: _reload,
                    icon: const Icon(Icons.refresh),
                  ),
                  if (widget.session.can('Agence', 'create'))
                    FilledButton.icon(
                      onPressed: () => _openForm(null),
                      icon: const Icon(Icons.add_location_alt_outlined),
                      label: Text(context.l10n.t('Ajouter')),
                    ),
                ],
              ),
            ),
            if (agences.isEmpty)
              const AppCard(child: EmptyPanel('Aucune agence'))
            else
              for (final agence in agences)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: AppCard(
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.location_city_outlined,
                        color: AppPalette.teal,
                      ),
                      title: Text('${agence['nom']} (${agence['code']})'),
                      subtitle: Text(_locationText(agence)),
                      trailing: Wrap(
                        spacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            formatScore(agence['dernierScore']),
                            style: const TextStyle(fontWeight: FontWeight.w900),
                          ),
                          if (widget.session.can('Agence', 'update'))
                            IconButton(
                              onPressed: () => _openForm(agence),
                              icon: const Icon(
                                Icons.edit_location_alt_outlined,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }

  Future<void> _openForm(Map<String, dynamic>? agence) async {
    final saved = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) =>
          _AgencyFormDialog(session: widget.session, agence: agence),
    );
    if (saved == null) return;

    final updated = agence == null ? saved : {...agence, ...saved};
    setState(() {
      final agences = [..._agences];
      final index = agences.indexWhere((item) => item['id'] == updated['id']);
      if (index == -1) {
        agences.add(updated);
      } else {
        agences[index] = updated;
      }
      agences.sort(
        (left, right) => '${left['nom']}'.compareTo('${right['nom']}'),
      );
      _agences = agences;
      _future = Future.value(_agences);
    });
    _syncAfterSave();
    if (!mounted) return;
    showAppSnackBar(context, message: context.l10n.t('Agence enregistree'));
  }

  static String _locationText(Map<String, dynamic> agence) {
    final parts =
        [
              agence['province'],
              agence['ville'],
              agence['commune'],
              agence['quartier'],
            ]
            .where((item) => item != null && item.toString().trim().isNotEmpty)
            .join(' - ');
    final gps = agence['latitude'] == null || agence['longitude'] == null
        ? ''
        : 'GPS ${agence['latitude']}, ${agence['longitude']}';
    return [parts, agence['adresse'], gps]
        .where((item) => item != null && item.toString().trim().isNotEmpty)
        .join('\n');
  }

  static List<Map<String, dynamic>> _asList(Object? value) {
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }
}

class _AgencyFormDialog extends StatefulWidget {
  const _AgencyFormDialog({required this.session, required this.agence});

  final AppSession session;
  final Map<String, dynamic>? agence;

  @override
  State<_AgencyFormDialog> createState() => _AgencyFormDialogState();
}

class _AgencyFormDialogState extends State<_AgencyFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nom;
  late final TextEditingController _code;
  late final TextEditingController _adresse;
  late final TextEditingController _telephone;
  late final TextEditingController _province;
  late final TextEditingController _ville;
  late final TextEditingController _commune;
  late final TextEditingController _quartier;
  late final TextEditingController _latitude;
  late final TextEditingController _longitude;
  bool _saving = false;
  List<Map<String, dynamic>> _photos = [];
  bool _loadingPhotos = false;

  @override
  void initState() {
    super.initState();
    final agence = widget.agence ?? const <String, dynamic>{};
    _nom = TextEditingController(text: agence['nom']?.toString() ?? '');
    _code = TextEditingController(text: agence['code']?.toString() ?? '');
    _adresse = TextEditingController(text: agence['adresse']?.toString() ?? '');
    _telephone = TextEditingController(
      text: agence['telephone']?.toString() ?? '',
    );
    _province = TextEditingController(
      text: agence['province']?.toString() ?? '',
    );
    _ville = TextEditingController(text: agence['ville']?.toString() ?? '');
    _commune = TextEditingController(text: agence['commune']?.toString() ?? '');
    _quartier = TextEditingController(
      text: agence['quartier']?.toString() ?? '',
    );
    _latitude = TextEditingController(
      text: agence['latitude']?.toString() ?? '',
    );
    _longitude = TextEditingController(
      text: agence['longitude']?.toString() ?? '',
    );
    if (widget.agence != null) {
      _loadPhotos();
    }
  }

  Future<void> _loadPhotos() async {
    setState(() => _loadingPhotos = true);
    try {
      final response = await widget.session.api.get('/agences/${widget.agence!['id']}/photos');
      if (mounted) {
        setState(() {
          _photos = List<Map<String, dynamic>>.from(response['data'] as List);
        });
      }
    } catch (_) {}
    if (mounted) setState(() => _loadingPhotos = false);
  }

  Future<void> _uploadPhoto() async {
    pickImage((bytes, name) async {
      setState(() => _saving = true);
      try {
        await widget.session.api.postMultipart(
          '/agences/${widget.agence!['id']}/photos',
          bytes: bytes,
          filename: name,
          fieldName: 'fichier',
          fields: {
            'description': 'Photo de l\'agence',
          },
        );
        _loadPhotos();
      } catch (error) {
        if (mounted) {
          showAppSnackBar(context, message: error.toString(), isError: true);
        }
      } finally {
        if (mounted) setState(() => _saving = false);
      }
    });
  }

  @override
  void dispose() {
    for (final controller in [
      _nom,
      _code,
      _adresse,
      _telephone,
      _province,
      _ville,
      _commune,
      _quartier,
      _latitude,
      _longitude,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final body = {
      'nom': _nom.text.trim(),
      'code': _code.text.trim(),
      'adresse': _adresse.text.trim(),
      'telephone': _telephone.text.trim(),
      'province': _province.text.trim(),
      'ville': _ville.text.trim(),
      'commune': _commune.text.trim(),
      'quartier': _quartier.text.trim(),
      'latitude': _latitude.text.trim().isEmpty
          ? null
          : num.parse(_latitude.text.trim().replaceAll(',', '.')),
      'longitude': _longitude.text.trim().isEmpty
          ? null
          : num.parse(_longitude.text.trim().replaceAll(',', '.')),
    };

    try {
      if (widget.agence == null) {
        final response = await widget.session.api.post('/agences', body: body);
        if (mounted) {
          Navigator.pop(
            context,
            Map<String, dynamic>.from(response['data'] as Map),
          );
        }
      } else {
        final response = await widget.session.api.put(
          '/agences/${widget.agence!['id']}',
          body: body,
        );
        if (mounted) {
          Navigator.pop(
            context,
            Map<String, dynamic>.from(response['data'] as Map),
          );
        }
      }
    } catch (error) {
      if (mounted) {
        showAppSnackBar(context, message: error.toString(), isError: true);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        context.l10n.t(
          widget.agence == null
              ? 'Ajouter une agence'
              : 'Modifier la localisation',
        ),
      ),
      content: SizedBox(
        width: 680,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(child: _field(_nom, 'Nom', required: true)),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 150,
                      child: _field(_code, 'Code', required: true),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: _field(_telephone, 'Telephone')),
                    const SizedBox(width: 10),
                    Expanded(child: _field(_province, 'Province')),
                    const SizedBox(width: 10),
                    Expanded(child: _field(_ville, 'Ville')),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: _field(_commune, 'Commune')),
                    const SizedBox(width: 10),
                    Expanded(child: _field(_quartier, 'Quartier')),
                  ],
                ),
                const SizedBox(height: 12),
                _field(_adresse, 'Adresse'),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _field(_latitude, 'Latitude', number: true),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _field(_longitude, 'Longitude', number: true),
                    ),
                  ],
                ),
                if (widget.agence != null) ...[
                  const Divider(height: 32),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        context.l10n.t('Photos de l\'agence'),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      OutlinedButton.icon(
                        onPressed: _saving ? null : _uploadPhoto,
                        icon: const Icon(Icons.add_a_photo_outlined),
                        label: Text(context.l10n.t('Ajouter une photo')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_loadingPhotos)
                    const Center(child: Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(),
                    ))
                  else if (_photos.isEmpty)
                    const EmptyPanel('Aucune photo pour le moment')
                  else
                    SizedBox(
                      height: 140,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: _photos.length,
                        itemBuilder: (context, index) {
                          final photo = _photos[index];
                          final url = '${widget.session.api.baseUrl}${photo['image']}';
                          return Padding(
                            padding: const EdgeInsets.only(right: 12),
                            child: InkWell(
                              onTap: () {
                                showDialog(
                                  context: context,
                                  builder: (context) => Dialog(
                                    child: InkWell(
                                      onTap: () => Navigator.pop(context),
                                      child: Image.network(url, fit: BoxFit.contain),
                                    ),
                                  ),
                                );
                              },
                              child: Container(
                                width: 140,
                                decoration: BoxDecoration(
                                  border: Border.all(color: AppPalette.line),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.network(
                                    url,
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) => const Center(
                                      child: Icon(Icons.broken_image_outlined),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: Text(context.l10n.t('Annuler')),
        ),
        FilledButton.icon(
          onPressed: _saving ? null : _save,
          icon: _saving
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
            _saving
                ? context.l10n.t('Enregistrement en cours')
                : context.l10n.t('Enregistrer'),
          ),
        ),
      ],
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool required = false,
    bool number = false,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: number
          ? const TextInputType.numberWithOptions(decimal: true, signed: true)
          : TextInputType.text,
      decoration: InputDecoration(labelText: context.l10n.t(label)),
      validator: (value) {
        final text = value?.trim() ?? '';
        if (required && text.isEmpty) return context.l10n.t('Requis');
        if (number &&
            text.isNotEmpty &&
            num.tryParse(text.replaceAll(',', '.')) == null) {
          return context.l10n.t('Nombre invalide');
        }
        return null;
      },
    );
  }
}
