import 'package:equatable/equatable.dart';
import '../../domain/entities/service.dart';

abstract class ServicePostState extends Equatable {
  const ServicePostState();

  @override
  List<Object?> get props => [];
}

class ServicePostInitial extends ServicePostState {
  const ServicePostInitial();
}

class ServicePostLoading extends ServicePostState {
  const ServicePostLoading();
}

class ServicePostSuccess extends ServicePostState {
  final Service service;

  const ServicePostSuccess(this.service);

  @override
  List<Object?> get props => [service];
}

class ServicePostError extends ServicePostState {
  final String message;

  const ServicePostError(this.message);

  @override
  List<Object?> get props => [message];
}
