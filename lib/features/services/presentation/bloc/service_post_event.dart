import 'package:equatable/equatable.dart';
import '../../domain/entities/service.dart';

abstract class ServicePostEvent extends Equatable {
  const ServicePostEvent();

  @override
  List<Object?> get props => [];
}

class SubmitServicePost extends ServicePostEvent {
  final String? serviceId;
  final String title;
  final String description;
  final double price;
  final String priceType;
  final String currency;
  final String categoryId;
  final String location;
  final List<String> imagePaths;
  final List<ServiceScheduleEntry> schedule;
  final double? latitude;
  final double? longitude;
  final String listingType;
  final String locationType;
  final String contactPhoneMode;
  final String? customPhone;

  const SubmitServicePost({
    this.serviceId,
    required this.title,
    required this.description,
    required this.price,
    this.priceType = 'fixed',
    this.currency = 'UZS',
    required this.categoryId,
    required this.location,
    this.imagePaths = const <String>[],
    this.schedule = const <ServiceScheduleEntry>[],
    this.latitude,
    this.longitude,
    this.listingType = 'offer',
    this.locationType = 'static',
    this.contactPhoneMode = 'registered',
    this.customPhone,
  });

  @override
  List<Object?> get props => [
    serviceId,
    title,
    description,
    price,
    priceType,
    currency,
    categoryId,
    location,
    imagePaths,
    schedule,
    latitude,
    longitude,
    listingType,
    locationType,
    contactPhoneMode,
    customPhone,
  ];
}
