import 'package:equatable/equatable.dart';
import '../../domain/entities/service.dart';

abstract class ServiceDetailsState extends Equatable {
  const ServiceDetailsState();

  @override
  List<Object?> get props => [];
}

class ServiceDetailsInitial extends ServiceDetailsState {
  const ServiceDetailsInitial();
}

class ServiceDetailsLoading extends ServiceDetailsState {
  const ServiceDetailsLoading();
}

class ServiceDetailsLoaded extends ServiceDetailsState {
  final Service service;

  const ServiceDetailsLoaded(this.service);

  @override
  List<Object?> get props => [service];
}

class ServiceDetailsError extends ServiceDetailsState {
  final String message;

  const ServiceDetailsError(this.message);

  @override
  List<Object?> get props => [message];
}
