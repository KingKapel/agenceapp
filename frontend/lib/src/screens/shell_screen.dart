import 'package:flutter/material.dart';

import '../session.dart';
import '../ui.dart';
import 'admin_screen.dart';
import 'agencies_screen.dart';
import 'dashboard_screen.dart';
import 'evaluations_screen.dart';
import 'resolutions_screen.dart';
import 'works_screen.dart';

class ShellScreen extends StatefulWidget {
  const ShellScreen({super.key, required this.session, required this.onLogout});

  final AppSession session;
  final VoidCallback onLogout;

  @override
  State<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends State<ShellScreen> {
  int _selectedIndex = 0;
  int? _generatedResolutionId;

  List<_ShellDestination> get _destinations {
    return [
      _ShellDestination(
        'Tableau de bord',
        Icons.dashboard_outlined,
        DashboardScreen(session: widget.session),
      ),
      if (widget.session.can('Agence', 'read'))
        _ShellDestination(
          'Agences',
          Icons.location_city_outlined,
          AgenciesScreen(session: widget.session),
        ),
      if (widget.session.can('Evaluation', 'read'))
        _ShellDestination(
          'Evaluations',
          Icons.fact_check_outlined,
          EvaluationsScreen(
            session: widget.session,
            onResolutionCreated: _openGeneratedResolution,
          ),
        ),
      if (widget.session.can('Resolution', 'read'))
        _ShellDestination(
          'Resolutions',
          Icons.groups_2_outlined,
          ResolutionsScreen(
            session: widget.session,
            autoOpenResolutionId: _generatedResolutionId,
            onAutoOpenHandled: () {
              if (_generatedResolutionId != null) {
                setState(() => _generatedResolutionId = null);
              }
            },
          ),
        ),
      if (widget.session.can('Travail', 'read'))
        _ShellDestination(
          'Travaux',
          Icons.construction_outlined,
          WorksScreen(session: widget.session),
        ),
      if (widget.session.can('Utilisateur', 'manage'))
        _ShellDestination(
          'Administration',
          Icons.admin_panel_settings_outlined,
          AdminScreen(session: widget.session),
        ),
    ];
  }

  void _openGeneratedResolution(int resolutionId) {
    final resolutionIndex = _destinations.indexWhere(
      (destination) => destination.label == 'Resolutions',
    );
    if (resolutionIndex < 0) return;
    setState(() {
      _generatedResolutionId = resolutionId;
      _selectedIndex = resolutionIndex;
    });
  }

  @override
  Widget build(BuildContext context) {
    final destinations = _destinations;
    if (_selectedIndex >= destinations.length) _selectedIndex = 0;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const FincaLogo(compact: true, showProductName: false),
            Text(
              '${widget.session.fullName} - ${widget.session.roleNames.join(', ')}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppPalette.muted,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: AppLanguageButton(),
          ),
          IconButton(
            onPressed: widget.onLogout,
            tooltip: context.l10n.t('Deconnexion'),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 920;
          final content = AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: destinations[_selectedIndex].page,
          );
          if (!wide) return content;

          return Row(
            children: [
              NavigationRail(
                minWidth: 84,
                selectedIndex: _selectedIndex,
                labelType: NavigationRailLabelType.all,
                backgroundColor: AppPalette.paper,
                onDestinationSelected: (index) =>
                    setState(() => _selectedIndex = index),
                destinations: [
                  for (final item in destinations)
                    NavigationRailDestination(
                      icon: Icon(item.icon),
                      label: Text(context.l10n.t(item.label)),
                    ),
                ],
              ),
              const VerticalDivider(width: 1, color: AppPalette.line),
              Expanded(child: content),
            ],
          );
        },
      ),
      bottomNavigationBar: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= 920) return const SizedBox.shrink();
          return NavigationBar(
            selectedIndex: _selectedIndex,
            onDestinationSelected: (index) =>
                setState(() => _selectedIndex = index),
            destinations: [
              for (final item in destinations)
                NavigationDestination(
                  icon: Icon(item.icon),
                  label: context.l10n.t(item.label),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _ShellDestination {
  const _ShellDestination(this.label, this.icon, this.page);

  final String label;
  final IconData icon;
  final Widget page;
}
