import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tressy/core/network/dio_client.dart';
import 'package:tressy/features/banner_offers/data/datasources/banner_offer_remote_datasource.dart';
import 'package:tressy/features/banner_offers/presentation/bloc/banner_offer_bloc.dart';
import 'package:tressy/features/banner_offers/presentation/bloc/banner_offer_state.dart';
import 'package:tressy/features/banner_offers/presentation/pages/banner_offer_page.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_bloc.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_state.dart';

import '../../helpers/widget_test_helpers.dart';

/// Answers the offers request with a real UAT response (banner 131, Noida).
class _RecordedDio extends DioClient {
  _RecordedDio(this.json);
  final Map<String, dynamic> json;

  @override
  Future<Response> post(
    String url, {
    data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    ProgressCallback? onSendProgress,
    ProgressCallback? onReceiveProgress,
  }) async =>
      Response(
        requestOptions: RequestOptions(path: url),
        statusCode: 200,
        data: json,
      );
}

void main() {
  setUpAll(() async {
    registerWidgetTestFallbacks();
    await initWidgetTestStorage(preferences: {'is_logged_in': false});
  });

  testWidgets('a real Noida response parses into the offer page salons',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final json = jsonDecode(
      File('test/features/banner_offers/fixtures/offers_131_noida.json')
          .readAsStringSync(),
    ) as Map<String, dynamic>;
    final bloc = BannerOfferBloc(
      remoteDataSource: BannerOfferRemoteDataSourceImpl(_RecordedDio(json)),
    );
    final favorites = MockFavoritesBloc();
    stubBlocBase<FavoritesBloc, FavoritesState>(favorites, const FavoritesState());

    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, __) => BlocProvider<FavoritesBloc>.value(
          value: favorites,
          child: MaterialApp(
            home: BannerOfferPage(
              bannerId: '131',
              latitude: 28.5355,
              longitude: 77.391,
              bloc: bloc,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(bloc.state.status, BannerOfferStatus.loaded);
    expect(bloc.state.offerSalons.length, 9);
    expect(bloc.state.signatureSalons.length, 5);
    expect(bloc.state.offerSalons.first.salonName, 'bidit raj testing saloon');
    expect(bloc.state.offerSalons.every((s) => s.highlightDeal != null), isTrue);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    unawaited(bloc.close());
    await tester.pump();
  });
}
