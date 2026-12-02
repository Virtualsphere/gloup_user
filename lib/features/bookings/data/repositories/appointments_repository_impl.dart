import 'package:dartz/dartz.dart';
import 'package:tressy/core/error/failures.dart';
import 'package:tressy/core/network/api_exception.dart';
import 'package:tressy/core/network/network_info.dart';
import 'package:tressy/core/network/repository_network_guard.dart';
import 'package:tressy/features/bookings/data/datasources/appointments_remote_datasource.dart';
import 'package:tressy/features/bookings/domain/entities/appointment_entity.dart';
import 'package:tressy/features/bookings/domain/repositories/appointments_repository.dart';

class AppointmentsRepositoryImpl implements AppointmentsRepository {
  final AppointmentsRemoteDataSource remoteDataSource;
  final NetworkInfo networkInfo;

  AppointmentsRepositoryImpl({
    required this.remoteDataSource,
    required this.networkInfo,
  });

  @override
  Future<Either<Failure, Map<String, List<AppointmentEntity>>>>
      getAllAppointments() async {
    final disconnected =
        await leftIfDisconnected<Map<String, List<AppointmentEntity>>>(
            networkInfo);
    if (disconnected != null) return disconnected;

    try {
      final result = await remoteDataSource.getAllAppointments();
      return Right({
        'upcoming': result['upcoming']!.map((m) => m.toEntity()).toList(),
        'completed': result['completed']!.map((m) => m.toEntity()).toList(),
        'cancelled': result['cancelled']!.map((m) => m.toEntity()).toList(),
      });
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    } on ApiException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (e) {
      return Left(ServerFailure('An unexpected error occurred'));
    }
  }

  @override
  Future<Either<Failure, void>> rescheduleAppointment({
    required int bookingId,
    required String bookingDate,
    required int slotId,
  }) async {
    final disconnected = await leftIfDisconnected<void>(networkInfo);
    if (disconnected != null) return disconnected;

    try {
      await remoteDataSource.rescheduleAppointment(
        bookingId: bookingId,
        bookingDate: bookingDate,
        slotId: slotId,
      );
      return const Right(null);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } on TimeoutException catch (e) {
      return Left(NetworkFailure(e.message));
    } on ApiException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (e) {
      return Left(ServerFailure('Could not reschedule booking'));
    }
  }

  @override
  Future<Either<Failure, String>> cancelAppointment({
    required int bookingId,
    required String reason,
    required String refundTo,
  }) async {
    final disconnected = await leftIfDisconnected<String>(networkInfo);
    if (disconnected != null) return disconnected;

    try {
      final msg = await remoteDataSource.cancelAppointment(
        bookingId: bookingId,
        reason: reason,
        refundTo: refundTo,
      );
      return Right(msg);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } on TimeoutException catch (e) {
      return Left(NetworkFailure(e.message));
    } on ApiException catch (e) {
      return Left(ServerFailure(e.message));
    } catch (e) {
      return Left(ServerFailure('Could not cancel booking'));
    }
  }
}
