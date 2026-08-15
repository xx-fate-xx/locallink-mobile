import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../domain/entities/job.dart';
import '../../../domain/entities/job_image.dart';
import '../../../domain/entities/job_type.dart';
import '../../../domain/usecases/post_job_usecase.dart';
import '../../../domain/usecases/update_job_usecase.dart';
import 'job_post_event.dart';
import 'job_post_state.dart';

class JobPostBloc extends Bloc<JobPostEvent, JobPostState> {
  final PostJobUseCase postJobUseCase;
  final UpdateJobUseCase updateJobUseCase;

  JobPostBloc({
    required this.postJobUseCase,
    required this.updateJobUseCase,
  }) : super(const JobPostInitial()) {
    on<SubmitJobPost>(_onSubmit);
  }

  Future<void> _onSubmit(
    SubmitJobPost event,
    Emitter<JobPostState> emit,
  ) async {
    emit(const JobPostLoading());

    final now = DateTime.now();
    final draft = Job(
      id: event.jobId ?? 'draft_${now.millisecondsSinceEpoch}',
      title: event.title,
      shortDescription: event.shortDescription,
      description: event.detailedDescription,
      price: event.price,
      currency: event.currency,
      paymentType: event.paymentType,
      location: event.location,
      latitude: event.latitude,
      longitude: event.longitude,
      locationType: event.locationType,
      contactPhoneMode: event.contactPhoneMode,
      customPhone: event.customPhone,
      categoryId: event.categoryId ?? '',
      jobType: JobTypeMapper.fromJson(event.jobType),
      workersNeeded: event.workersNeeded,
      skills: event.skills,
      images: event.imagePaths
          .map((path) => JobImage(id: path, url: path))
          .toList(),
      status: 'ACTIVE',
      ownerName: 'Current User',
      ownerAvatarUrl: null,
      isMine: true,
      createdAt: now,
    );

    if (event.jobId != null) {
      // Update existing job
      final result = await updateJobUseCase(UpdateJobParams(
        jobId: event.jobId!,
        job: draft,
      ));
      result.fold(
        (failure) => emit(JobPostError(failure.message)),
        (job) => emit(JobPostSuccess(job)),
      );
    } else {
      // Create new job
      final result = await postJobUseCase(PostJobParams(draft));
      result.fold(
        (failure) => emit(JobPostError(failure.message)),
        (job) => emit(JobPostSuccess(job)),
      );
    }
  }
}
