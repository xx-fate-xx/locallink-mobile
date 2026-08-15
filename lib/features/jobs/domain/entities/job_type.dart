enum JobType { emergency, oneTime, shortTerm, longTerm, hashar }

class JobTypeMapper {
  static JobType fromJson(dynamic value) {
    switch ((value ?? '').toString().toLowerCase()) {
      case 'emergency':
        return JobType.emergency;
      case 'onetime':
      case 'one_time':
      case 'one-time':
        return JobType.oneTime;
      case 'shortterm':
      case 'short_term':
      case 'short-term':
        return JobType.shortTerm;
      case 'longterm':
      case 'long_term':
      case 'long-term':
        return JobType.longTerm;
      case 'hashar':
        return JobType.hashar;
      case 'daily':
        return JobType.oneTime;
      default:
        return JobType.oneTime;
    }
  }

  static String toJson(JobType value) {
    switch (value) {
      case JobType.emergency:
        return 'emergency';
      case JobType.oneTime:
        return 'one_time';
      case JobType.shortTerm:
        return 'short_term';
      case JobType.longTerm:
        return 'long_term';
      case JobType.hashar:
        return 'hashar';
    }
  }
}
