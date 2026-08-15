import 'package:equatable/equatable.dart';

abstract class JobPostEvent extends Equatable {
  const JobPostEvent();

  @override
  List<Object?> get props => [];
}

class SubmitJobPost extends JobPostEvent {
  final String? jobId;
  final String title;
  final String shortDescription;
  final String detailedDescription;
  final double price;
  final String currency;
  final String paymentType;
  final String jobType;
  final String? categoryId;
  final String location;
  final int workersNeeded;
  final List<String> skills;
  final List<String> imagePaths;
  final double? latitude;
  final double? longitude;
  final String locationType;
  final String contactPhoneMode;
  final String? customPhone;

  const SubmitJobPost({
    this.jobId,
    required this.title,
    required this.shortDescription,
    required this.detailedDescription,
    required this.price,
    this.currency = 'UZS',
    required this.paymentType,
    required this.jobType,
    this.categoryId,
    required this.location,
    this.workersNeeded = 1,
    required this.skills,
    this.imagePaths = const [],
    this.latitude,
    this.longitude,
    this.locationType = 'static',
    this.contactPhoneMode = 'registered',
    this.customPhone,
  });

  @override
  List<Object?> get props => [
    jobId,
    title,
    shortDescription,
    detailedDescription,
    price,
    currency,
    paymentType,
    jobType,
    categoryId,
    location,
    workersNeeded,
    skills,
    imagePaths,
    latitude,
    longitude,
    locationType,
    contactPhoneMode,
    customPhone,
  ];
}
