import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../app/di/injection.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/utils/listing_owner_action_handler.dart';
import '../../domain/entities/service.dart';
import '../bloc/services_list_bloc.dart';
import '../bloc/services_list_event.dart';
import '../bloc/services_list_state.dart';
import '../widgets/service_card.dart';

class MyServicesPage extends StatelessWidget {
  const MyServicesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<ServicesListBloc>()
        ..add(const ChangeServicesTab(ServicesTab.myServices)),
      child: const _MyServicesView(),
    );
  }
}

class _MyServicesView extends StatelessWidget {
  const _MyServicesView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: Text(AppLocalizations.of(context)!.myServicesTitle),
      ),
      body: BlocBuilder<ServicesListBloc, ServicesListState>(
        builder: (context, state) {
          if (state.isLoading && state.services.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          if (state.errorMessage != null && state.services.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  state.errorMessage!,
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          if (state.services.isEmpty) {
            return Center(
              child: Text(
                AppLocalizations.of(context)!.servicesNoServicesYet,
                style: GoogleFonts.balsamiqSans(
                  fontSize: 14,
                  color: const Color(0xFF696969),
                ),
                textAlign: TextAlign.center,
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: state.services.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final service = state.services[index];
              void refresh() {
                context.read<ServicesListBloc>().add(const LoadServices());
              }

              return ServiceCard(
                service: service,
                onTap: () => context.push('/services/${service.id}'),
                onEditTap: () =>
                    context.push('/services/post?serviceId=${service.id}'),
                onRequestLiveTap: () => handleListingRequestLive(
                  context: context,
                  type: 'service',
                  id: service.id.toString(),
                  onDone: refresh,
                ),
                onStartLiveTrackingTap: () => handleListingStartApprovedLive(
                  context: context,
                  type: 'service',
                  id: service.id.toString(),
                  onDone: refresh,
                ),
                onStopLiveTrackingTap: () => handleListingStopLive(
                  context: context,
                  type: 'service',
                  id: service.id.toString(),
                  onDone: refresh,
                ),
                onToggleActiveTap: () => handleListingToggleActive(
                  context: context,
                  type: 'service',
                  id: service.id.toString(),
                  currentlyActive: service.status.toUpperCase() == 'ACTIVE',
                  onDone: refresh,
                ),
                onDeleteTap: () => handleListingDelete(
                  context: context,
                  type: 'service',
                  id: service.id.toString(),
                  onDone: refresh,
                ),
              );
            },
          );
        },
      ),
    );
  }
}

Future<void> _showServiceQuickPreview(BuildContext context, Service service) async {
  final l10n = AppLocalizations.of(context)!;
  final byDay = <String, ServiceScheduleEntry>{
    for (final item in service.schedule) item.day: item,
  };

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    builder: (sheetContext) {
      return Container(
        decoration: BoxDecoration(
          color: Theme.of(sheetContext).colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD3D7DE),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    service.title,
                    style: GoogleFonts.balsamiqSans(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF2E3F55),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${service.price.toStringAsFixed(0)} ${service.currency}',
                    style: GoogleFonts.balsamiqSans(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF3473B1),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.servicesScheduleTitle,
                    style: GoogleFonts.balsamiqSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF2E3F55),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ..._weekdayCodes.map((code) {
                    final entry = byDay[code];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _weekdayLabel(code, l10n),
                              style: GoogleFonts.balsamiqSans(
                                fontSize: 13,
                                color: const Color(0xFF2E3F55),
                              ),
                            ),
                          ),
                          Text(
                            entry == null ? l10n.servicesWeekendLabel : '${entry.from} - ${entry.to}',
                            style: GoogleFonts.balsamiqSans(
                              fontSize: 12,
                              color: entry == null
                                  ? const Color(0xFF95A4B8)
                                  : const Color(0xFF3473B1),
                              fontWeight:
                                  entry == null ? FontWeight.w400 : FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        context.push('/services/${service.id}');
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF3473B1),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(l10n.myServicesOpenDetails),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

const List<String> _weekdayCodes = [
  'monday',
  'tuesday',
  'wednesday',
  'thursday',
  'friday',
  'saturday',
  'sunday',
];

String _weekdayLabel(String code, AppLocalizations l10n) {
  switch (code) {
    case 'monday': return l10n.servicesWeekdayMonday;
    case 'tuesday': return l10n.servicesWeekdayTuesday;
    case 'wednesday': return l10n.servicesWeekdayWednesday;
    case 'thursday': return l10n.servicesWeekdayThursday;
    case 'friday': return l10n.servicesWeekdayFriday;
    case 'saturday': return l10n.servicesWeekdaySaturday;
    case 'sunday': return l10n.servicesWeekdaySunday;
    default: return code;
  }
}

