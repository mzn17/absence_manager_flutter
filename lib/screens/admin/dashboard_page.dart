import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../services/school_service.dart';
import '../../widgets/common.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late Future<DashboardData> _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _future = SchoolService.dashboard();
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      onRefresh: () async => setState(_reload),
      children: [
        PageHeader(
          title: 'Tableau de bord',
          subtitle: 'Vue d’ensemble de l’année universitaire.',
          icon: Icons.dashboard_outlined,
          action: IconButton(
            tooltip: 'Actualiser',
            onPressed: () => setState(_reload),
            icon: const Icon(Icons.refresh),
          ),
        ),
        AsyncView<DashboardData>(
          future: _future,
          onRetry: () => setState(_reload),
          builder: (data) => _buildContent(data),
        ),
      ],
    );
  }

  Widget _buildContent(DashboardData data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 900
                ? 4
                : constraints.maxWidth >= 560
                    ? 2
                    : 2;
            final itemWidth =
                (constraints.maxWidth - (columns - 1) * 12) / columns;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: itemWidth,
                  child: StatCard(
                    label: 'Étudiants',
                    value: '${data.etudiants}',
                    icon: Icons.school_outlined,
                  ),
                ),
                SizedBox(
                  width: itemWidth,
                  child: StatCard(
                    label: 'Enseignants',
                    value: '${data.enseignants}',
                    icon: Icons.co_present_outlined,
                    color: const Color(0xFF0F766E),
                  ),
                ),
                SizedBox(
                  width: itemWidth,
                  child: StatCard(
                    label: 'Classes',
                    value: '${data.classes}',
                    icon: Icons.groups_outlined,
                    color: const Color(0xFF7C3AED),
                  ),
                ),
                SizedBox(
                  width: itemWidth,
                  child: StatCard(
                    label: 'Matières',
                    value: '${data.matieres}',
                    icon: Icons.menu_book_outlined,
                    color: const Color(0xFFB45309),
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: softColor(AppTheme.primary),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.calendar_month_outlined,
                      color: AppTheme.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Semestre actif',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (data.semestreActif != null)
                    StatusChip(status: data.semestreActif!.statut),
                ],
              ),
              const SizedBox(height: 16),
              if (data.semestreActif == null)
                Text(
                  'Aucun semestre actif. Créez un semestre puis activez-le '
                  'depuis l’onglet « Semestres ».',
                  style: TextStyle(color: Colors.grey.shade700),
                )
              else ...[
                Text(
                  '${data.semestreActif!.libelle} · '
                  '${data.semestreActif!.anneeUniversitaire}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  data.semestreActif!.periodLabel,
                  style: TextStyle(color: Colors.grey.shade600),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Icon(
                      Icons.today_outlined,
                      size: 18,
                      color: Colors.grey,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${data.seancesAujourdhui} séance(s) prévue(s) aujourd’hui · '
                      '${formatDateWithWeekday(DateTime.now())}',
                      style: TextStyle(
                        color: Colors.grey.shade700,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Organisation du semestre',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Text(
                '1. Activez le semestre · 2. Créez les classes et matières · '
                '3. Inscrivez les étudiants · 4. Affectez les enseignants · '
                '5. Créez l’emploi du temps. Les séances sont générées '
                'automatiquement.',
                style: TextStyle(
                  color: Colors.grey.shade600,
                  height: 1.5,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
