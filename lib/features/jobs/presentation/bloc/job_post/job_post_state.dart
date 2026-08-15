import 'package:equatable/equatable.dart';
import '../../../domain/entities/job.dart';

abstract class JobPostState extends Equatable {
  const JobPostState();

  @override
  List<Object?> get props => [];
}

class JobPostInitial extends JobPostState {
  const JobPostInitial();
}

class JobPostLoading extends JobPostState {
  const JobPostLoading();
}

class JobPostSuccess extends JobPostState {
  final Job job;

  const JobPostSuccess(this.job);

  @override
  List<Object?> get props => [job];
}

class JobPostError extends JobPostState {
  final String message;

  const JobPostError(this.message);

  @override
  List<Object?> get props => [message];
}
