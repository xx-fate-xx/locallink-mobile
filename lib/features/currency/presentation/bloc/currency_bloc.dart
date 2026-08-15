import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../domain/repositories/currency_repository.dart';
import 'currency_event.dart';
import 'currency_state.dart';

class CurrencyBloc extends Bloc<CurrencyEvent, CurrencyState> {
  final CurrencyRepository _repository;
  final AuthBloc _authBloc;
  StreamSubscription? _authSubscription;

  CurrencyBloc(this._repository, this._authBloc) : super(const CurrencyState()) {
    on<FetchRatesEvent>(_onFetchRates);
    on<UpdateActiveCurrencyEvent>(_onUpdateActiveCurrency);

    // Initial load
    final initialAuthState = _authBloc.state;
    if (initialAuthState is AuthAuthenticated) {
      add(UpdateActiveCurrencyEvent(initialAuthState.user.currency));
    }

    // Listen to profile updates
    _authSubscription = _authBloc.stream.listen((authState) {
      if (authState is AuthAuthenticated) {
        add(UpdateActiveCurrencyEvent(authState.user.currency));
      }
    });
  }

  Future<void> _onFetchRates(
    FetchRatesEvent event,
    Emitter<CurrencyState> emit,
  ) async {
    emit(state.copyWith(isLoading: true, error: null));
    try {
      final rates = await _repository.getRates();
      emit(state.copyWith(rates: rates, isLoading: false));
    } catch (e) {
      emit(state.copyWith(
        isLoading: false,
        error: e.toString(),
      ));
    }
  }

  void _onUpdateActiveCurrency(
    UpdateActiveCurrencyEvent event,
    Emitter<CurrencyState> emit,
  ) {
    emit(state.copyWith(currentCurrency: event.currency));
  }

  double convert(double amount, String from, String to) {
    if (from == to) return amount;
    final rates = state.rates;
    final usdAmount = amount / (rates[from] ?? 1.0);
    return usdAmount * (rates[to] ?? 1.0);
  }

  @override
  Future<void> close() {
    _authSubscription?.cancel();
    return super.close();
  }
}
