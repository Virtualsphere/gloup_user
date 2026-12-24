import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tressy/core/error/failures.dart';
import 'package:tressy/features/bookings/data/bookings_offline_cache.dart';
import 'package:tressy/features/bookings/data/pending_payment_store.dart';
import 'package:tressy/features/bookings/domain/entities/appointment_entity.dart';
import 'package:tressy/features/bookings/domain/usecases/get_all_appointments_usecase.dart';
import 'package:tressy/features/bookings/presentation/bloc/appointments_event.dart';
import 'package:tressy/features/bookings/presentation/bloc/appointments_state.dart';

class AppointmentsBloc extends Bloc<AppointmentsEvent, AppointmentsState> {
  final GetAllAppointmentsUseCase getAllAppointmentsUseCase;

  AppointmentsBloc({required this.getAllAppointmentsUseCase})
      : super(const AppointmentsState()) {
    on<LoadAppointmentsEvent>(_onLoadAppointments);
    on<ResetAppointmentsEvent>(_onResetAppointments);
  }

  void _onResetAppointments(
    ResetAppointmentsEvent event,
    Emitter<AppointmentsState> emit,
  ) {
    emit(const AppointmentsState());
  }

  Future<void> _onLoadAppointments(
    LoadAppointmentsEvent event,
    Emitter<AppointmentsState> emit,
  ) async {
    emit(state.copyWith(isLoading: true));
    final result = await getAllAppointmentsUseCase();
    result.fold(
      (failure) {
        // No internet: show the bookings (and PINs) saved on the phone.
        final saved =
            failure is NetworkFailure ? BookingsOfflineCache.read() : null;
        if (saved == null) {
          emit(state.copyWith(isLoading: false, errorMessage: failure.message));
          return;
        }
        List<AppointmentEntity> entities(String key) =>
            saved.lists[key]!.map((m) => m.toEntity()).toList();
        emit(state.copyWith(
          isLoading: false,
          upcoming: entities('upcoming'),
          completed: entities('completed'),
          cancelled: entities('cancelled'),
          isOffline: true,
          offlineSavedAt: saved.savedAt,
        ));
      },
      (data) {
        // Bookings the server now confirms are no longer "payment pending".
        PendingPaymentStore.reconcile(data['upcoming'] ?? const []);
        emit(AppointmentsState(
        upcoming: data['upcoming'] ?? [],
        completed: data['completed'] ?? [],
        cancelled: data['cancelled'] ?? [],
        ));
      },
    );
  }
}
