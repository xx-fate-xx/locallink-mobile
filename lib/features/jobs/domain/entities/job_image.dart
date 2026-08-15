import 'package:equatable/equatable.dart';

class JobImage extends Equatable {
  final String id;
  final String url;
  final bool isPrimary;

  const JobImage({
    required this.id,
    required this.url,
    this.isPrimary = false,
  });

  @override
  List<Object?> get props => [id, url, isPrimary];
}
