import 'package:flutter/widgets.dart';

enum AppLanguage {
  french(Locale('fr'), 'FR', 'Francais'),
  english(Locale('en'), 'EN', 'English');

  const AppLanguage(this.locale, this.shortLabel, this.nativeLabel);

  final Locale locale;
  final String shortLabel;
  final String nativeLabel;

  static AppLanguage fromLocale(Locale locale) {
    return AppLanguage.values.firstWhere(
      (language) => language.locale.languageCode == locale.languageCode,
      orElse: () => AppLanguage.french,
    );
  }
}

class AppLanguageScope extends InheritedWidget {
  const AppLanguageScope({
    super.key,
    required this.locale,
    required this.onLocaleChanged,
    required super.child,
  });

  final Locale locale;
  final ValueChanged<Locale> onLocaleChanged;

  static AppLanguageScope of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<AppLanguageScope>();
    assert(scope != null, 'AppLanguageScope is missing from the widget tree.');
    return scope!;
  }

  @override
  bool updateShouldNotify(AppLanguageScope oldWidget) {
    return locale != oldWidget.locale ||
        onLocaleChanged != oldWidget.onLocaleChanged;
  }
}

class AppLocalizations {
  const AppLocalizations(this.locale);

  final Locale locale;

  static const supportedLocales = [Locale('fr'), Locale('en')];

  static const delegate = _AppLocalizationsDelegate();

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static AppLocalizations forLocale(Locale locale) => AppLocalizations(locale);

  bool get isEnglish => locale.languageCode == 'en';

  String t(String key) {
    final language = _values[locale.languageCode] ?? _values['fr']!;
    return language[key] ?? _values['fr']![key] ?? key;
  }

  String languageName(AppLanguage language) {
    if (language == AppLanguage.french) return t('Francais');
    return t('Anglais');
  }

  String status(String? value) {
    final normalized = value ?? 'INCONNU';
    return t(normalized.replaceAll('_', ' '));
  }
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => AppLocalizations.supportedLocales.any(
    (item) => item.languageCode == locale.languageCode,
  );

  @override
  Future<AppLocalizations> load(Locale locale) async =>
      AppLocalizations(locale);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

extension AppLocalizationsX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}

const _values = <String, Map<String, String>>{
  'fr': {
    'Qualite Agence': 'Resolva',
    'FINCA': 'Resolva',
    'Langue': 'Langue',
    'Francais': 'Francais',
    'Anglais': 'Anglais',
    'Connexion': 'Connexion',
    'URL API': 'URL API',
    'Email': 'Email',
    'Mot de passe': 'Mot de passe',
    'Entrer': 'Entrer',
    'URL API invalide': 'URL API invalide',
    'Email invalide': 'Email invalide',
    'Mot de passe requis': 'Mot de passe requis',
    'Monitoring, evaluation ponderee, comite de resolution et suivi des travaux correctifs.':
        'Monitoring, evaluation ponderee, comite de resolution et suivi des travaux correctifs.',
    'RBAC temporel': 'RBAC temporel',
    'Score automatique': 'Score automatique',
    'Workflow correctif': 'Workflow correctif',
    'Audit complet': 'Audit complet',
    'Deconnexion': 'Deconnexion',
    'Reessayer': 'Reessayer',
    'INCONNU': 'INCONNU',
    'CLOTUREE BONNE': 'BONNE AGENCE',
    'CLOTUREE': 'CLOTUREE',
    'VALIDE': 'VALIDE',
    'TERMINEE': 'TERMINEE',
    'MAUVAISE AGENCE': 'MAUVAISE AGENCE',
    'EN ATTENTE': 'EN ATTENTE',
    'APPROUVEE': 'APPROUVEE',
    'EN COURS': 'EN COURS',
    'TERMINE': 'TERMINE',
    'ARCHIVEE': 'ARCHIVEE',
    'Tableau de bord': 'Tableau de bord',
    'Agences': 'Agences',
    'Evaluations': 'Evaluations',
    'Resolutions': 'Resolutions',
    'Travaux': 'Travaux',
    'Administration': 'Administration',
    'Vue d\'ensemble': 'Vue d\'ensemble',
    'Travaux ouverts': 'Travaux ouverts',
    'Dernieres evaluations': 'Dernieres evaluations',
    'Derniere evaluation': 'Derniere evaluation',
    'Classement agences': 'Classement agences',
    'Travaux a suivre': 'Travaux a suivre',
    'Aucune donnee': 'Aucune donnee',
    'Code': 'Code',
    'Responsable': 'Responsable',
    'Echeance': 'Echeance',
    'Agences et localisation': 'Agences et localisation',
    'Ajouter': 'Ajouter',
    'Aucune agence': 'Aucune agence',
    'Ajouter une agence': 'Ajouter une agence',
    'Modifier la localisation': 'Modifier la localisation',
    'Nom': 'Nom',
    'Telephone': 'Telephone',
    'Province': 'Province',
    'Ville': 'Ville',
    'Commune': 'Commune',
    'Quartier': 'Quartier',
    'Adresse': 'Adresse',
    'Latitude': 'Latitude',
    'Longitude': 'Longitude',
    'Annuler': 'Annuler',
    'Enregistrer': 'Enregistrer',
    'Enregistrement en cours': 'Enregistrement en cours',
    'Evaluation creee': 'Evaluation creee',
    'Evaluation enregistree': 'Evaluation enregistree',
    'Evaluation cloturee': 'Evaluation cloturee',
    'Evaluation cloturee et resolution creee':
        'Evaluation cloturee et resolution creee',
    'Avis enregistre': 'Avis enregistre',
    'Agence enregistree': 'Agence enregistree',
    'Utilisateur enregistre': 'Utilisateur enregistre',
    'Role attribue': 'Role attribue',
    'Role revoque': 'Role revoque',
    'Resolution approuvee': 'Resolution approuvee',
    'Travail cree': 'Travail cree',
    'Travail mis a jour': 'Travail mis a jour',
    'Preuve ajoutee': 'Preuve ajoutee',
    'Travail valide': 'Travail valide',
    'Requis': 'Requis',
    'Nombre invalide': 'Nombre invalide',
    'Nouvelle': 'Nouvelle',
    'Aucune evaluation': 'Aucune evaluation',
    'items': 'items',
    'creee le': 'creee le',
    'Nouvelle evaluation': 'Nouvelle evaluation',
    'Agence': 'Agence',
    'Creer': 'Creer',
    'localisation non renseignee': 'localisation non renseignee',
    'Evaluation': 'Evaluation',
    'Score': 'Score',
    'Agence sans localisation': 'Agence sans localisation',
    'Localisation': 'Localisation',
    'Etat': 'Etat',
    'Bon': 'Bon',
    'Moyen': 'Moyen',
    'Mauvais': 'Mauvais',
    'Observation': 'Observation',
    'Notes saisies': 'Notes saisies',
    'Fermer': 'Fermer',
    'Calculer et cloturer': 'Calculer et classer',
    'Resolutions du comite': 'Resolutions du comite',
    'Aucune resolution': 'Aucune resolution',
    'avis': 'avis',
    'travaux': 'travaux',
    'points mal notes': 'points mal notes',
    'Resolution': 'Resolution',
    'Adoption': 'Adoption',
    'Rapport des points mal notes': 'Rapport des points mal notes',
    'Aucun point mal note': 'Aucun point mal note',
    'Telecharger le rapport PDF': 'Telecharger le rapport PDF',
    'Avis du comite': 'Avis du comite',
    'Aucun avis': 'Aucun avis',
    'Travaux planifies': 'Travaux planifies',
    'Ajouter un avis': 'Ajouter un avis',
    'Avis': 'Avis',
    'Points negatifs': 'Points negatifs',
    'Approuver': 'Approuver',
    'Travail': 'Travail',
    'Planifier un travail': 'Planifier un travail',
    'ID responsable': 'ID responsable',
    'Responsable des travaux': 'Responsable des travaux',
    'Aucun responsable disponible': 'Aucun responsable disponible',
    'Travaux correctifs': 'Travaux correctifs',
    'Aucun travail': 'Aucun travail',
    'Preuves': 'Preuves',
    'Aucune preuve': 'Aucune preuve',
    'Validation finale': 'Validation finale',
    'Non valide': 'Non valide',
    'Mettre a jour': 'Mettre a jour',
    'Mettre a jour le travail': 'Mettre a jour le travail',
    'Statut': 'Statut',
    'En attente': 'En attente',
    'En cours': 'En cours',
    'Termine': 'Termine',
    'Commentaire d\'avancement': 'Commentaire d\'avancement',
    'Ajouter une preuve': 'Ajouter une preuve',
    'Chemin ou URL du fichier': 'Chemin ou URL du fichier',
    'Description': 'Description',
    'Remarque finale': 'Remarque finale',
    'Valider': 'Valider',
    'Valide': 'Valide',
    'Utilisateur': 'Utilisateur',
    'Utilisateurs': 'Utilisateurs',
    'Aucun utilisateur': 'Aucun utilisateur',
    'aucun role actif': 'aucun role actif',
    'Nouvel utilisateur': 'Nouvel utilisateur',
    'Prenom': 'Prenom',
    'Postnom': 'Postnom',
    'Contact': 'Contact',
    'Mot de passe initial': 'Mot de passe initial',
    'Role initial': 'Role initial',
    'Roles': 'Roles',
    'Aucune attribution': 'Aucune attribution',
    'Attribuer': 'Attribuer',
    'Attribuer un role': 'Attribuer un role',
    'Role': 'Role',
    'Motif': 'Motif',
  },
  'en': {
    'Qualite Agence': 'Agency Quality',
    'FINCA': 'FINCA',
    'Langue': 'Language',
    'Francais': 'French',
    'Anglais': 'English',
    'Connexion': 'Sign in',
    'URL API': 'API URL',
    'Email': 'Email',
    'Mot de passe': 'Password',
    'Entrer': 'Enter',
    'URL API invalide': 'Invalid API URL',
    'Email invalide': 'Invalid email',
    'Mot de passe requis': 'Password required',
    'Monitoring, evaluation ponderee, comite de resolution et suivi des travaux correctifs.':
        'Monitoring, weighted evaluation, resolution committee and corrective work tracking.',
    'RBAC temporel': 'Time-based RBAC',
    'Score automatique': 'Automatic score',
    'Workflow correctif': 'Corrective workflow',
    'Audit complet': 'Full audit',
    'Deconnexion': 'Sign out',
    'Reessayer': 'Retry',
    'INCONNU': 'UNKNOWN',
    'CLOTUREE BONNE': 'GOOD AGENCY',
    'CLOTUREE': 'CLOSED',
    'VALIDE': 'VALIDATED',
    'TERMINEE': 'COMPLETED',
    'MAUVAISE AGENCE': 'POOR AGENCY',
    'EN ATTENTE': 'PENDING',
    'APPROUVEE': 'APPROVED',
    'EN COURS': 'IN PROGRESS',
    'TERMINE': 'DONE',
    'ARCHIVEE': 'ARCHIVED',
    'Tableau de bord': 'Dashboard',
    'Agences': 'Agencies',
    'Evaluations': 'Evaluations',
    'Resolutions': 'Resolutions',
    'Travaux': 'Work',
    'Administration': 'Administration',
    'Vue d\'ensemble': 'Overview',
    'Travaux ouverts': 'Open work',
    'Dernieres evaluations': 'Latest evaluations',
    'Derniere evaluation': 'Latest evaluation',
    'Classement agences': 'Agency ranking',
    'Travaux a suivre': 'Work to follow',
    'Aucune donnee': 'No data',
    'Code': 'Code',
    'Responsable': 'Owner',
    'Echeance': 'Due date',
    'Agences et localisation': 'Agencies and location',
    'Ajouter': 'Add',
    'Aucune agence': 'No agency',
    'Ajouter une agence': 'Add an agency',
    'Modifier la localisation': 'Edit location',
    'Nom': 'Name',
    'Telephone': 'Phone',
    'Province': 'Province',
    'Ville': 'City',
    'Commune': 'Municipality',
    'Quartier': 'District',
    'Adresse': 'Address',
    'Latitude': 'Latitude',
    'Longitude': 'Longitude',
    'Annuler': 'Cancel',
    'Enregistrer': 'Save',
    'Enregistrement en cours': 'Saving',
    'Evaluation creee': 'Evaluation created',
    'Evaluation enregistree': 'Evaluation saved',
    'Evaluation cloturee': 'Evaluation closed',
    'Evaluation cloturee et resolution creee':
        'Evaluation closed and resolution created',
    'Avis enregistre': 'Opinion saved',
    'Agence enregistree': 'Agency saved',
    'Utilisateur enregistre': 'User saved',
    'Role attribue': 'Role assigned',
    'Role revoque': 'Role revoked',
    'Resolution approuvee': 'Resolution approved',
    'Travail cree': 'Work created',
    'Travail mis a jour': 'Work updated',
    'Preuve ajoutee': 'Evidence added',
    'Travail valide': 'Work validated',
    'Requis': 'Required',
    'Nombre invalide': 'Invalid number',
    'Nouvelle': 'New',
    'Aucune evaluation': 'No evaluation',
    'items': 'items',
    'creee le': 'created on',
    'Nouvelle evaluation': 'New evaluation',
    'Agence': 'Agency',
    'Creer': 'Create',
    'localisation non renseignee': 'location not provided',
    'Evaluation': 'Evaluation',
    'Score': 'Score',
    'Agence sans localisation': 'Agency without location',
    'Localisation': 'Location',
    'Etat': 'State',
    'Bon': 'Good',
    'Moyen': 'Average',
    'Mauvais': 'Poor',
    'Observation': 'Observation',
    'Notes saisies': 'Entered notes',
    'Fermer': 'Close',
    'Calculer et cloturer': 'Calculate and classify',
    'Resolutions du comite': 'Committee resolutions',
    'Aucune resolution': 'No resolution',
    'avis': 'opinions',
    'travaux': 'work items',
    'points mal notes': 'low-scored points',
    'Resolution': 'Resolution',
    'Adoption': 'Adoption',
    'Rapport des points mal notes': 'Low-scored points report',
    'Aucun point mal note': 'No low-scored point',
    'Telecharger le rapport PDF': 'Download PDF report',
    'Avis du comite': 'Committee opinions',
    'Aucun avis': 'No opinion',
    'Travaux planifies': 'Planned work',
    'Ajouter un avis': 'Add an opinion',
    'Avis': 'Opinion',
    'Points negatifs': 'Negative points',
    'Approuver': 'Approve',
    'Travail': 'Work',
    'Planifier un travail': 'Plan work',
    'ID responsable': 'Owner ID',
    'Responsable des travaux': 'Work owner',
    'Aucun responsable disponible': 'No eligible work owner is available',
    'Travaux correctifs': 'Corrective work',
    'Aucun travail': 'No work',
    'Preuves': 'Evidence',
    'Aucune preuve': 'No evidence',
    'Validation finale': 'Final validation',
    'Non valide': 'Not validated',
    'Mettre a jour': 'Update',
    'Mettre a jour le travail': 'Update work',
    'Statut': 'Status',
    'En attente': 'Pending',
    'En cours': 'In progress',
    'Termine': 'Done',
    'Commentaire d\'avancement': 'Progress comment',
    'Ajouter une preuve': 'Add evidence',
    'Chemin ou URL du fichier': 'File path or URL',
    'Description': 'Description',
    'Remarque finale': 'Final note',
    'Valider': 'Validate',
    'Valide': 'Valid',
    'Utilisateur': 'User',
    'Utilisateurs': 'Users',
    'Aucun utilisateur': 'No user',
    'aucun role actif': 'no active role',
    'Nouvel utilisateur': 'New user',
    'Prenom': 'First name',
    'Postnom': 'Middle name',
    'Contact': 'Contact',
    'Mot de passe initial': 'Initial password',
    'Role initial': 'Initial role',
    'Roles': 'Roles',
    'Aucune attribution': 'No assignment',
    'Attribuer': 'Assign',
    'Attribuer un role': 'Assign a role',
    'Role': 'Role',
    'Motif': 'Reason',
  },
};
