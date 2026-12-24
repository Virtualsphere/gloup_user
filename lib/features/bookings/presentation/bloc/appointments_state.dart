import 'package:tressy/features/bookings/domain/entities/appointment_entity.dart';

class AppointmentsState {
  final bool isLoading;
  final List<AppointmentEntity> upcoming;
  final List<AppointmentEntity> completed;
  final List<AppointmentEntity> cancelled;
  final String? errorMessage;

  /// Shown from the copy saved on the phone because there is no internet.
  final bool isOffline;
  final DateTime? offlineSavedAt;

  const AppointmentsState({
    this.isLoading = false,
    this.upcoming = const [],
    this.completed = const [],
    this.cancelled = const [],
    this.errorMessage,
    this.isOffline = false,
    this.offlineSavedAt,
  });

  AppointmentsState copyWith({
    bool? isLoading,
    List<AppointmentEntity>? upcoming,
    List<AppointmentEntity>? completed,
    List<AppointmentEntity>? cancelled,
    String? errorMessage,
    bool? isOffline,
    DateTime? offlineSavedAt,
  }) {
    return AppointmentsState(
      isLoading: isLoading ?? this.isLoading,
      upcoming: upcoming ?? this.upcoming,
      completed: completed ?? this.completed,
      cancelled: cancelled ?? this.cancelled,
      errorMessage: errorMessage,
      isOffline: isOffline ?? this.isOffline,
      offlineSavedAt: offlineSavedAt ?? this.offlineSavedAt,
    );
  }
}
