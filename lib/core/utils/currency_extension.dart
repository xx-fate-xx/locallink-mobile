import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/currency/presentation/bloc/currency_bloc.dart';

extension CurrencyFormatter on num {
  String toCurrency(BuildContext context, {required String from, bool listen = true}) {
    // 1. Get target currency from AuthBloc
    final authState = listen 
        ? context.watch<AuthBloc>().state 
        : context.read<AuthBloc>().state;
    final toCurrency = authState is AuthAuthenticated
        ? authState.user.currency
        : 'UZS';

    // 2. Get conversion logic from CurrencyBloc
    final currencyState = listen 
        ? context.watch<CurrencyBloc>().state 
        : context.read<CurrencyBloc>().state;
    final convertedAmount = currencyState.convert(toDouble(), from: from, to: toCurrency);

    // 3. Format the converted amount based on the target currency symbol/style
    final formatMap = {
      'USD': NumberFormat.currency(locale: 'en_US', symbol: '\$', decimalDigits: 2),
      'UZS': NumberFormat.currency(locale: 'uz_UZ', symbol: 'so\'m', decimalDigits: 0, customPattern: '#,##0 ¤'),
      'RUB': NumberFormat.currency(locale: 'ru_RU', symbol: '₽', decimalDigits: 2),
    };

    final formatter = formatMap[toCurrency.toUpperCase()] ?? NumberFormat.currency(locale: 'uz_UZ', symbol: toCurrency, decimalDigits: 0);

    return formatter.format(convertedAmount).trim();
  }
}
