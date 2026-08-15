import 'package:equatable/equatable.dart';
import '../../../domain/entities/job.dart';
import '../../../domain/entities/job_interaction.dart';

enum JobDetailsSuccessType { apply, reply, confirm, reject }

abstract class JobDetailsState extends Equatable {
  const JobDetailsState();

  @override
  List<Object?> get props => [];
}

class JobDetailsInitial extends JobDetailsState {
  const JobDetailsInitial();
}

class JobDetailsLoading extends JobDetailsState {
  const JobDetailsLoading();
}

class JobDetailsLoaded extends JobDetailsState {
  final Job job;
  final List<JobInteraction> interactions;
  final bool isApplying;
  final bool appliedSuccessfully;
  final int successVersion;
  final JobDetailsSuccessType? successType;
  final String? lastAppliedInteractionType;
  final String? lastAppliedInteractionId;
  final double? lastAppliedExpectedPrice;

  const JobDetailsLoaded({
    required this.job,
    this.interactions = const [],
    this.isApplying = false,
    this.appliedSuccessfully = false,
    this.successVersion = 0,
    this.successType,
    this.lastAppliedInteractionType,
    this.lastAppliedInteractionId,
    this.lastAppliedExpectedPrice,
  });

  JobDetailsLoaded copyWith({
    Job? job,
    List<JobInteraction>? interactions,
    bool? isApplying,
    bool? appliedSuccessfully,
    int? successVersion,
    JobDetailsSuccessType? successType,
    String? lastAppliedInteractionType,
    String? lastAppliedInteractionId,
    double? lastAppliedExpectedPrice,
  }) {
    return JobDetailsLoaded(
      job: job ?? this.job,
      interactions: interactions ?? this.interactions,
      isApplying: isApplying ?? this.isApplying,
      appliedSuccessfully: appliedSuccessfully ?? this.appliedSuccessfully,
      successVersion: successVersion ?? this.successVersion,
      successType: successType,
      lastAppliedInteractionType:
          lastAppliedInteractionType ?? this.lastAppliedInteractionType,
      lastAppliedInteractionId:
          lastAppliedInteractionId ?? this.lastAppliedInteractionId,
      lastAppliedExpectedPrice:
          lastAppliedExpectedPrice ?? this.lastAppliedExpectedPrice,
    );
  }

  @override
  List<Object?> get props => [
    job,
    interactions,
    isApplying,
    appliedSuccessfully,
    successVersion,
    successType,
    lastAppliedInteractionType,
    lastAppliedInteractionId,
    lastAppliedExpectedPrice,
  ];
}

class JobDetailsError extends JobDetailsState {
  final String message;

  const JobDetailsError(this.message);

  @override
  List<Object?> get props => [message];
}
