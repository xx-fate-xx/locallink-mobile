import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:dio/dio.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/dio_client.dart';
import '../../../auth/data/models/user_model.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_event.dart';
import '../bloc/currency_bloc.dart';
import '../bloc/currency_event.dart';

abstract class CurrencyCubitState {
  const CurrencyCubitState();
}

class CurrencyCubitInitial extends CurrencyCubitState {
  const CurrencyCubitInitial();
}

class CurrencyCubitLoading extends CurrencyCubitState {
  const CurrencyCubitLoading();
}

class CurrencyCubitSuccess extends CurrencyCubitState {
  const CurrencyCubitSuccess();
}

class CurrencyCubitError extends CurrencyCubitState {
  final String message;
  const CurrencyCubitError(this.message);
}

class CurrencyCubit extends Cubit<CurrencyCubitState> {
  final DioClient _dioClient;
  final AuthBloc _authBloc;
  final CurrencyBloc _currencyBloc;

  CurrencyCubit(
    this._dioClient,
    this._authBloc,
    this._currencyBloc,
  ) : super(const CurrencyCubitInitial());

  Future<void> changeCurrency(String newCurrency) async {
    emit(const CurrencyCubitLoading());
    try {
      final dio = _dioClient.dio;
      final response = await dio.patch(
        ApiConstants.userProfile,
        data: {
          'currency': newCurrency,
        },
      );

      final updated = UserModel.fromJson(response.data as Map<String, dynamic>);
      
      // Update AuthBloc state
      _authBloc.add(ProfileUpdatedEvent(updated));
      
      // Update CurrencyBloc state
      _currencyBloc.add(UpdateActiveCurrencyEvent(newCurrency));

      emit(const CurrencyCubitSuccess());
    } on DioException catch (e) {
      final msg = (e.response?.data as Map<String, dynamic>?)?['message'] as String?
          ?? 'Ошибка обновления валюты / Error updating currency';
      emit(CurrencyCubitError(msg));
    } catch (e) {
      emit(CurrencyCubitError(e.toString()));
    }
  }
}
