import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/di/injection.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../shared/services/live_listing_manager.dart';
import '../../../../l10n/app_localizations.dart';
import '../bloc/jobs_list/jobs_list_bloc.dart';
import '../bloc/jobs_list/jobs_list_event.dart';
import '../bloc/jobs_list/jobs_list_state.dart';
import '../widgets/job_card.dart';

class MyJobsPage extends StatelessWidget {
  const MyJobsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) {
        final bloc = getIt<JobsListBloc>();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!bloc.isClosed) {
            bloc.add(const ChangeJobsTab(JobsTab.myJobs));
          }
        });
        return bloc;
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(AppLocalizations.of(context)!.jobsMyJobsTitle),
          centerTitle: false,
        ),
        body: SafeArea(
          child: BlocBuilder<JobsListBloc, JobsListState>(
            builder: (context, state) {
              if (state.isLoading) {
                return const Center(child: CircularProgressIndicator());
              }

              if (state.errorMessage != null && state.errorMessage!.isNotEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(state.errorMessage!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: () => context.read<JobsListBloc>().add(const LoadJobs()),
                          child: Text(AppLocalizations.of(context)!.commonRetry),
                        ),
                      ],
                    ),
                  ),
                );
              }

              return Column(
                children: [
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFD9E1EE)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            AppLocalizations.of(context)!.jobsMyCount(state.jobs.length),
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => context.push('/jobs'),
                          icon: const Icon(Icons.add),
                          label: Text(AppLocalizations.of(context)!.commonNew),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: state.jobs.isEmpty
                        ? _EmptyMyJobs(
                            onCreate: () => context.push('/jobs'),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            itemCount: state.jobs.length,
                            separatorBuilder: (context, index) => const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final job = state.jobs[index];
                              return JobCard(
                                job: job,
                                onTap: () => context.push('/jobs/${job.id}'),
                                onStopLiveTrackingTap: job.locationType == 'live'
                                    ? () async {
                                        try {
                                          getIt<LiveListingManager>().stop(type: 'job', id: job.id.toString());
                                          final path = ApiConstants.stopLiveTracking
                                              .replaceAll('{type}', 'job')
                                              .replaceAll('{id}', job.id.toString());
                                          await getIt<DioClient>().dio.post<void>(path);
                                          if (context.mounted) {
                                            context.read<JobsListBloc>().add(const LoadJobs());
                                          }
                                        } catch (_) {}
                                      }
                                    : null,
                                onStartLiveTrackingTap: job.locationType == 'static' && job.isMine
                                    ? () async {
                                        try {
                                          final path = ApiConstants.startLiveTracking
                                              .replaceAll('{type}', 'job')
                                              .replaceAll('{id}', job.id.toString());
                                          await getIt<DioClient>().dio.post<void>(path);
                                          getIt<LiveListingManager>().start(type: 'job', id: job.id.toString());
                                          if (context.mounted) {
                                            context.read<JobsListBloc>().add(const LoadJobs());
                                          }
                                        } catch (_) {}
                                      }
                                    : null,
                              );
                            },
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _EmptyMyJobs extends StatelessWidget {
  final VoidCallback onCreate;

  const _EmptyMyJobs({required this.onCreate});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.work_outline, size: 40, color: Color(0xFF7B8BA0)),
            const SizedBox(height: 10),
            Text(
              AppLocalizations.of(context)!.jobsNoJobsYetMy,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              AppLocalizations.of(context)!.jobsNoJobsHint,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: const Color(0xFF5F6F83),
                  ),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add),
              label: Text(AppLocalizations.of(context)!.jobsGoToJobs),
            ),
          ],
        ),
      ),
    );
  }
}
