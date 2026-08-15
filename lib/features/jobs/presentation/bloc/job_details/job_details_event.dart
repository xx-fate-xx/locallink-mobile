import 'package:equatable/equatable.dart';

abstract class JobDetailsEvent extends Equatable {
  const JobDetailsEvent();

  @override
  List<Object?> get props => [];
}

class LoadJobDetails extends JobDetailsEvent {
  final String jobId;

  const LoadJobDetails(this.jobId);

  @override
  List<Object?> get props => [jobId];
}

class ApplyToJobPressed extends JobDetailsEvent {
  final String jobId;
  final String? message;
  final double? expectedPrice;
  final String? interactionType;
  final double? latitude;
  final double? longitude;

  const ApplyToJobPressed({
    required this.jobId,
    this.message,
    this.expectedPrice,
    this.interactionType,
    this.latitude,
    this.longitude,
  });

  @override
  List<Object?> get props => [
    jobId,
    message,
    expectedPrice,
    interactionType,
    latitude,
    longitude,
  ];
}

class ReplyToInteraction extends JobDetailsEvent {
  final String interactionId;
  final String message;
  final String? parentReplyId;

  const ReplyToInteraction({
    required this.interactionId,
    required this.message,
    this.parentReplyId,
  });

  @override
  List<Object?> get props => [interactionId, message, parentReplyId];
}

class ConfirmContractor extends JobDetailsEvent {
  final String interactionId;

  const ConfirmContractor({required this.interactionId});

  @override
  List<Object?> get props => [interactionId];
}

class RejectContractor extends JobDetailsEvent {
  final String interactionId;

  const RejectContractor({required this.interactionId});

  @override
  List<Object?> get props => [interactionId];
}

class RefreshJobInteractions extends JobDetailsEvent {
  final String jobId;

  const RefreshJobInteractions({required this.jobId});

  @override
  List<Object?> get props => [jobId];
}
