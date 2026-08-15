import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/di/injection.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/utils/listing_owner_action_handler.dart';
import '../bloc/products_list_bloc.dart';
import '../bloc/products_list_event.dart';
import '../bloc/products_list_state.dart';
import '../widgets/product_card.dart';

class MyProductsPage extends StatelessWidget {
  const MyProductsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) {
        final bloc = getIt<ProductsListBloc>();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!bloc.isClosed) {
            bloc.add(const ChangeMarketTab(MarketTab.myMarket));
          }
        });
        return bloc;
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(AppLocalizations.of(context)!.marketMyListings),
          centerTitle: false,
        ),
        body: SafeArea(
          child: BlocBuilder<ProductsListBloc, ProductsListState>(
            builder: (context, state) {
              if (state.isLoading) {
                return const Center(child: CircularProgressIndicator());
              }

              if (state.errorMessage != null && state.errorMessage!.isNotEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(state.errorMessage!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: () => context.read<ProductsListBloc>().add(const LoadMarket()),
                          child: Text(AppLocalizations.of(context)!.commonRetry),
                        ),
                      ],
                    ),
                  ),
                );
              }

              return Column(
                children: [
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFD9E1EE)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            AppLocalizations.of(context)!.marketListingCount(state.products.length),
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => context.push('/market'),
                          icon: const Icon(Icons.add),
                          label: Text(AppLocalizations.of(context)!.marketNew),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: state.products.isEmpty
                        ? _EmptyMyProducts(
                            onCreate: () => context.push('/market'),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            itemCount: state.products.length,
                            separatorBuilder: (context, index) => const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final product = state.products[index];
                              void refresh() {
                                context
                                    .read<ProductsListBloc>()
                                    .add(const LoadMarket());
                              }

                              return ProductCard(
                                product: product,
                                onTap: () => context.push('/market/products/${product.id}'),
                                onEditTap: () => context
                                    .push('/market/post?productId=${product.id}'),
                                onRequestLiveTap: () => handleListingRequestLive(
                                  context: context,
                                  type: 'market',
                                  id: product.id.toString(),
                                  onDone: refresh,
                                ),
                                onStartLiveTrackingTap: () =>
                                    handleListingStartApprovedLive(
                                  context: context,
                                  type: 'market',
                                  id: product.id.toString(),
                                  onDone: refresh,
                                ),
                                onStopLiveTrackingTap: () => handleListingStopLive(
                                  context: context,
                                  type: 'market',
                                  id: product.id.toString(),
                                  onDone: refresh,
                                ),
                                onToggleActiveTap: () =>
                                    handleListingToggleActive(
                                  context: context,
                                  type: 'market',
                                  id: product.id.toString(),
                                  currentlyActive:
                                      product.status.toUpperCase() == 'ACTIVE',
                                  onDone: refresh,
                                ),
                                onDeleteTap: () => handleListingDelete(
                                  context: context,
                                  type: 'market',
                                  id: product.id.toString(),
                                  onDone: refresh,
                                ),
                              );
                            },
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _EmptyMyProducts extends StatelessWidget {
  final VoidCallback onCreate;

  const _EmptyMyProducts({required this.onCreate});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.work_outline, size: 40, color: Color(0xFF7B8BA0)),
            const SizedBox(height: 10),
            Text(
              AppLocalizations.of(context)!.marketNoListings,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              AppLocalizations.of(context)!.marketCreateFirstListing,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: const Color(0xFF5F6F83),
                  ),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add),
              label: Text(AppLocalizations.of(context)!.marketGoToMarket),
            ),
          ],
        ),
      ),
    );
  }
}
