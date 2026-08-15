import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/foundation.dart';
import '../../../domain/entities/job_interaction.dart';
import '../../../domain/usecases/apply_for_job_usecase.dart';
import '../../../domain/usecases/confirm_contractor_usecase.dart';
import '../../../domain/usecases/get_job_details_usecase.dart';
import '../../../domain/usecases/get_job_interactions_usecase.dart';
import '../../../domain/usecases/reject_contractor_usecase.dart';
import '../../../domain/usecases/reply_to_interaction_usecase.dart';
import 'job_details_event.dart';
import 'job_details_state.dart';

class JobDetailsBloc extends Bloc<JobDetailsEvent, JobDetailsState> {
  final GetJobDetailsUseCase getJobDetailsUseCase;
  final ApplyForJobUseCase applyForJobUseCase;
  final GetJobInteractionsUseCase getJobInteractionsUseCase;
  final ReplyToInteractionUseCase replyToInteractionUseCase;
  final ConfirmContractorUseCase confirmContractorUseCase;
  final RejectContractorUseCase rejectContractorUseCase;
  bool _isRefreshingInteractions = false;

  JobDetailsBloc({
    required this.getJobDetailsUseCase,
    required this.applyForJobUseCase,
    required this.getJobInteractionsUseCase,
    required this.replyToInteractionUseCase,
    required this.confirmContractorUseCase,
    required this.rejectContractorUseCase,
  }) : super(const JobDetailsInitial()) {
    on<LoadJobDetails>(_onLoadJobDetails);
    on<ApplyToJobPressed>(_onApplyToJob);
    on<ReplyToInteraction>(_onReplyToInteraction);
    on<ConfirmContractor>(_onConfirmContractor);
    on<RejectContractor>(_onRejectContractor);
    on<RefreshJobInteractions>(_onRefreshJobInteractions);
  }

  Future<void> _onLoadJobDetails(
    LoadJobDetails event,
    Emitter<JobDetailsState> emit,
  ) async {
    emit(const JobDetailsLoading());
    final jobResult = await getJobDetailsUseCase(event.jobId);
    await jobResult.fold(
      (failure) async => emit(JobDetailsError(failure.message)),
      (job) async {
        final interactions = await _loadInteractionsSafe(event.jobId);
        emit(JobDetailsLoaded(job: job, interactions: interactions));
      },
    );
  }

  Future<void> _onApplyToJob(
    ApplyToJobPressed event,
    Emitter<JobDetailsState> emit,
  ) async {
    final current = state;
    if (current is! JobDetailsLoaded) return;

    emit(
      current.copyWith(
        isApplying: true,
        appliedSuccessfully: false,
        successType: null,
        lastAppliedInteractionType: event.interactionType
            ?.trim()
            .toLowerCase(),
      ),
    );
    final result = await applyForJobUseCase(
      ApplyForJobParams(
        jobId: event.jobId,
        message: event.message,
        expectedPrice: event.expectedPrice,
        interactionType: event.interactionType,
        latitude: event.latitude,
        longitude: event.longitude,
      ),
    );

    await result.fold(
      (failure) async => emit(JobDetailsError(failure.message)),
      (interactionId) async {
        final interactions = await _loadInteractionsSafe(
          event.jobId,
          fallback: current.interactions,
        );
        emit(
          current.copyWith(
            interactions: interactions,
            isApplying: false,
            appliedSuccessfully: true,
            successVersion: current.successVersion + 1,
            successType: JobDetailsSuccessType.apply,
            lastAppliedInteractionType: event.interactionType
                ?.trim()
                .toLowerCase(),
            lastAppliedInteractionId: interactionId,
            lastAppliedExpectedPrice: event.expectedPrice,
          ),
        );
      },
    );
  }

  Future<List<JobInteraction>> _loadInteractionsSafe(
    String jobId, {
    List<JobInteraction> fallback = const <JobInteraction>[],
  }) async {
    final interactionsResult = await getJobInteractionsUseCase(jobId);
    return interactionsResult.fold(
      (_) => fallback,
      (interactions) => interactions,
    );
  }

  Future<void> _onReplyToInteraction(
    ReplyToInteraction event,
    Emitter<JobDetailsState> emit,
  ) async {
    final current = state;
    if (current is! JobDetailsLoaded) return;

    final result = await replyToInteractionUseCase(
      ReplyToInteractionParams(
        interactionId: event.interactionId,
        message: event.message,
        parentReplyId: event.parentReplyId,
      ),
    );

    await result.fold(
      (failure) async => emit(JobDetailsError(failure.message)),
      (_) async {
        final interactions = await _loadInteractionsSafe(
          current.job.id,
          fallback: current.interactions,
        );
        emit(
          current.copyWith(
            interactions: interactions,
            appliedSuccessfully: true,
            successVersion: current.successVersion + 1,
            successType: JobDetailsSuccessType.reply,
          ),
        );
      },
    );
  }

  Future<void> _onConfirmContractor(
    ConfirmContractor event,
    Emitter<JobDetailsState> emit,
  ) async {
    final current = state;
    if (current is! JobDetailsLoaded) return;

    final result = await confirmContractorUseCase(
      ConfirmContractorParams(interactionId: event.interactionId),
    );

    await result.fold(
      (failure) async => emit(JobDetailsError(failure.message)),
      (_) async {
        final interactions = await _loadInteractionsSafe(
          current.job.id,
          fallback: current.interactions,
        );
        emit(
          current.copyWith(
            interactions: interactions,
            appliedSuccessfully: true,
            successVersion: current.successVersion + 1,
            successType: JobDetailsSuccessType.confirm,
          ),
        );
      },
    );
  }

  Future<void> _onRejectContractor(
    RejectContractor event,
    Emitter<JobDetailsState> emit,
  ) async {
    final current = state;
    if (current is! JobDetailsLoaded) return;

    final result = await rejectContractorUseCase(
      RejectContractorParams(interactionId: event.interactionId),
    );

    await result.fold(
      (failure) async => emit(JobDetailsError(failure.message)),
      (_) async {
        final interactions = await _loadInteractionsSafe(
          current.job.id,
          fallback: current.interactions,
        );
        emit(
          current.copyWith(
            interactions: interactions,
            appliedSuccessfully: true,
            successVersion: current.successVersion + 1,
            successType: JobDetailsSuccessType.reject,
          ),
        );
      },
    );
  }

  Future<void> _onRefreshJobInteractions(
    RefreshJobInteractions event,
    Emitter<JobDetailsState> emit,
  ) async {
    final current = state;
    if (current is! JobDetailsLoaded) return;
    if (current.job.id != event.jobId) return;
    if (_isRefreshingInteractions) return;

    _isRefreshingInteractions = true;

    try {
      final interactions = await _loadInteractionsSafe(
        event.jobId,
        fallback: current.interactions,
      );

      if (listEquals(interactions, current.interactions)) {
        return;
      }

      emit(current.copyWith(interactions: interactions));
    } finally {
      _isRefreshingInteractions = false;
    }
  }
}
