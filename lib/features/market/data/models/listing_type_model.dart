import '../../domain/entities/listing_type.dart';

class ListingTypeModel {
	ListingTypeModel._();

	static ListingType fromJson(dynamic value) {
		if (value is String) {
			return ListingTypeX.fromApiValue(value);
		}
		return ListingType.sell;
	}

	static String toJson(ListingType type) {
		return type.apiValue;
	}
}
