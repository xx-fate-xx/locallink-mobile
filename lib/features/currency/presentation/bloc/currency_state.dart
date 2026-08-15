class CurrencyState {
  final Map<String, double> rates;
  final String currentCurrency;
  final bool isLoading;
  final String? error;

  const CurrencyState({
    this.rates = const {'USD': 1.0, 'UZS': 12800.0, 'RUB': 92.0},
    this.currentCurrency = 'UZS',
    this.isLoading = false,
    this.error,
  });

  CurrencyState copyWith({
    Map<String, double>? rates,
    String? currentCurrency,
    bool? isLoading,
    String? error,
  }) {
    return CurrencyState(
      rates: rates ?? this.rates,
      currentCurrency: currentCurrency ?? this.currentCurrency,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
    );
  }

  double convert(double amount, {required String from, required String to}) {
    final normalizedFrom = from.toUpperCase();
    final normalizedTo = to.toUpperCase();
    
    if (normalizedFrom == normalizedTo) return amount;
    
    final fromRate = rates[normalizedFrom];
    final toRate = rates[normalizedTo];
    
    if (fromRate == null || toRate == null) {
      return amount; // Fallback if rates aren't loaded or supported
    }
    
    final amountInUSD = amount / fromRate;
    return amountInUSD * toRate;
  }
}
