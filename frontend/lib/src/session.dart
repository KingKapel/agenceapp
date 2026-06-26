import 'api_client.dart';

class AppSession {
  AppSession({required this.api, required this.user});

  final ApiClient api;
  final Map<String, dynamic> user;

  String get fullName => [user['prenom'], user['nom']]
      .where((part) => part != null && part.toString().trim().isNotEmpty)
      .join(' ');

  List<Map<String, dynamic>> get roles => _asMapList(user['roles']);

  List<Map<String, dynamic>> get permissions => _asMapList(user['permissions']);

  List<String> get roleNames => roles.map((role) => role['nom']?.toString()).whereType<String>().toList();

  bool hasRole(String code) => roles.any((role) => role['code'] == code);

  bool can(String ressource, String action) {
    if (hasRole('admin_systeme')) return true;
    return permissions.any((permission) => permission['ressource'] == ressource && permission['action'] == action);
  }

  static List<Map<String, dynamic>> _asMapList(Object? value) {
    if (value is! List) return const [];
    return value.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
  }
}