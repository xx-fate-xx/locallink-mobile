abstract class CurrencyEvent {
  const CurrencyEvent();
}

class FetchRatesEvent extends CurrencyEvent {
  const FetchRatesEvent();
}

class UpdateActiveCurrencyEvent extends CurrencyEvent {
  final String currency;
  const UpdateActiveCurrencyEvent(this.currency);
}

