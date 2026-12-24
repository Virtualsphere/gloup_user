import 'package:tressy/features/bookings/data/bookings_offline_cache.dart';
import 'package:dio/dio.dart';
import 'package:tressy/core/constants/api_routes.dart';
import 'package:tressy/core/network/api_exception.dart';
import 'package:tressy/core/network/dio_client.dart';
import 'package:tressy/features/bookings/data/models/appointment_model.dart';

abstract class AppointmentsRemoteDataSource {
  Future<Map<String, List<AppointmentModel>>> getAllAppointments();

  Future<void> rescheduleAppointment({
    required int bookingId,
    required String bookingDate,
    required int slotId,
  });

  Future<String> cancelAppointment({
    required int bookingId,
    required String reason,
    required String refundTo,
  });
}

class AppointmentsRemoteDataSourceImpl implements AppointmentsRemoteDataSource {
  final DioClient dioClient;

  AppointmentsRemoteDataSourceImpl(this.dioClient);

  @override
  Future<Map<String, List<AppointmentModel>>> getAllAppointments() async {
    try {
      final response = await dioClient.post(ApiRoutes.getAllAppointments);

      final data = response.data['data'] as Map<String, dynamic>;

      final upcoming = (data['upcoming'] as List<dynamic>? ?? [])
          .map((e) => AppointmentModel.fromJson(e as Map<String, dynamic>))
          .toList();

      final completed = (data['completed'] as List<dynamic>? ?? [])
          .map((e) => AppointmentModel.fromJson(e as Map<String, dynamic>))
          .toList();

      final cancelled = (data['cancelled'] as List<dynamic>? ?? [])
          .map((e) => AppointmentModel.fromJson(e as Map<String, dynamic>))
          .toList();

      await BookingsOfflineCache.save(data);
      return {'upcoming': upcoming, 'completed': completed, 'cancelled': cancelled};
    } on DioException catch (e) {
      throw _handleDioException(e);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(message: 'Unexpected error: ${e.toString()}');
    }
  }

  @override
  Future<void> rescheduleAppointment({
    required int bookingId,
    required String bookingDate,
    required int slotId,
  }) async {
    try {
      final response = await dioClient.post(
        ApiRoutes.updateBooking,
        data: {
          'id': bookingId,
          'booking_date': bookingDate,
          'slot_id': slotId,
        },
      );
      final body = response.data;
      if (body is Map && body['status'] != null && body['status'] != 200 && body['success'] == false) {
        throw ApiException(
          message: body['message']?.toString() ?? 'Could not reschedule booking',
          statusCode: response.statusCode,
        );
      }
    } on DioException catch (e) {
      throw _handleDioException(e);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(message: 'Unexpected error: ${e.toString()}');
    }
  }

  @override
  Future<String> cancelAppointment({
    required int bookingId,
    required String reason,
    required String refundTo,
  }) async {
    try {
      final response = await dioClient.post(
        ApiRoutes.initiateRefund,
        data: {
          'id': bookingId,
          'reason': reason,
          'refund_to': refundTo,
        },
      );
      // Best-effort cancellation feedback logging; ignore errors
      try {
        await dioClient.post(
          ApiRoutes.feedback,
          data: {
            'type': 'cancel_booking',
            'reason': reason,
            'appointment_id': bookingId,
          },
        );
      } catch (_) {}

      final body = response.data;
      if (body is Map) {
        final data = body['data'];
        if (data is String && data.isNotEmpty) return data;
        if (body['message'] is String && (body['message'] as String).isNotEmpty) {
          return body['message'] as String;
        }
      }
      return 'Order cancelled successfully';
    } on DioException catch (e) {
      throw _handleDioException(e);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(message: 'Unexpected error: ${e.toString()}');
    }
  }

  ApiException _handleDioException(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return TimeoutException();
      case DioExceptionType.connectionError:
        return NetworkException(message: 'No internet connection');
      case DioExceptionType.badResponse:
        final statusCode = e.response?.statusCode;
        final message = e.response?.data['message'] ?? e.message;
        if (statusCode == 401) return UnauthorizedException(message: message);
        return ApiException(
            message: message ?? 'Request failed', statusCode: statusCode);
      default:
        return ApiException(message: e.message ?? 'Unknown error occurred');
    }
  }
}
