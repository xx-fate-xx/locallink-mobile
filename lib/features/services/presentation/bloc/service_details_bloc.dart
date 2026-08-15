import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/usecases/get_service_details_usecase.dart';
import 'service_details_event.dart';
import 'service_details_state.dart';

class ServiceDetailsBloc
    extends Bloc<ServiceDetailsEvent, ServiceDetailsState> {
  final GetServiceDetailsUseCase getServiceDetailsUseCase;

  ServiceDetailsBloc({required this.getServiceDetailsUseCase})
    : super(const ServiceDetailsInitial()) {
    on<LoadServiceDetails>(_onLoad);
  }

  Future<void> _onLoad(
    LoadServiceDetails event,
    Emitter<ServiceDetailsState> emit,
  ) async {
    emit(const ServiceDetailsLoading());
    final result = await getServiceDetailsUseCase(event.serviceId);
    result.fold(
      (failure) => emit(ServiceDetailsError(failure.message)),
      (service) => emit(ServiceDetailsLoaded(service)),
    );
  }
}
