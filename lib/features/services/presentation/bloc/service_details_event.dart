import 'package:equatable/equatable.dart';

abstract class ServiceDetailsEvent extends Equatable {
  const ServiceDetailsEvent();

  @override
  List<Object?> get props => [];
}

class LoadServiceDetails extends ServiceDetailsEvent {
  final String serviceId;

  const LoadServiceDetails(this.serviceId);

  @override
  List<Object?> get props => [serviceId];
}
