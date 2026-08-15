enum ListingType {
	sell,
	buy,
	free,
}

extension ListingTypeX on ListingType {
	String get label {
		switch (this) {
			case ListingType.sell:
				return 'SELL';
			case ListingType.buy:
				return 'BUY';
			case ListingType.free:
				return 'FREE';
		}
	}

	String get apiValue {
		switch (this) {
			case ListingType.sell:
				return 'sell';
			case ListingType.buy:
				return 'buy';
			case ListingType.free:
				return 'free';
		}
	}

	static ListingType fromApiValue(String value) {
		switch (value.toLowerCase()) {
			case 'sell':
				return ListingType.sell;
			case 'buy':
				return ListingType.buy;
			case 'free':
				return ListingType.free;
			default:
				return ListingType.sell;
		}
	}
}

