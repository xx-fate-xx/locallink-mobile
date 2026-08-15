import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/entities/service.dart';
import '../../domain/usecases/post_service_usecase.dart';
import '../../domain/usecases/update_service_usecase.dart';
import 'service_post_event.dart';
import 'service_post_state.dart';

class ServicePostBloc extends Bloc<ServicePostEvent, ServicePostState> {
  final PostServiceUseCase postServiceUseCase;
  final UpdateServiceUseCase updateServiceUseCase;

  ServicePostBloc({
    required this.postServiceUseCase,
    required this.updateServiceUseCase,
  }) : super(const ServicePostInitial()) {
    on<SubmitServicePost>(_onSubmit);
  }

  Future<void> _onSubmit(
    SubmitServicePost event,
    Emitter<ServicePostState> emit,
  ) async {
    emit(const ServicePostLoading());

    final now = DateTime.now();
    final draft = Service(
      id: event.serviceId ?? 'draft_${now.millisecondsSinceEpoch}',
      title: event.title,
      description: event.description,
      price: event.price,
      priceType: event.priceType,
      currency: event.currency,
      location: event.location,
      categoryId: event.categoryId,
      listingType: event.listingType,
      rating: 0,
      reviewsCount: 0,
      status: 'ACTIVE',
      ownerName: 'Current User',
      ownerAvatarUrl: null,
      isMine: true,
      createdAt: now,
      latitude: event.latitude,
      longitude: event.longitude,
      schedule: List<ServiceScheduleEntry>.unmodifiable(event.schedule),
      images: List<String>.unmodifiable(event.imagePaths),
      locationType: event.locationType,
      contactPhoneMode: event.contactPhoneMode,
      customPhone: event.customPhone,
    );

    if (event.serviceId != null) {
      final result = await updateServiceUseCase(UpdateServiceParams(
        serviceId: event.serviceId!,
        service: draft,
      ));
      result.fold(
        (failure) => emit(ServicePostError(failure.message)),
        (service) => emit(ServicePostSuccess(service)),
      );
    } else {
      final result = await postServiceUseCase(PostServiceParams(draft));
      result.fold(
        (failure) => emit(ServicePostError(failure.message)),
        (service) => emit(ServicePostSuccess(service)),
      );
    }
  }
}
