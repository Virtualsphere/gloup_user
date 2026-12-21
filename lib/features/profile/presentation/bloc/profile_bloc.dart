import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tressy/core/error/failures.dart';
import 'package:tressy/core/lifecycle/session_lifecycle_manager.dart';
import 'package:tressy/core/services/app_analytics_service.dart';
import 'package:tressy/features/profile/domain/usecases/get_profile_usecase.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_event.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_state.dart';

class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {
  final GetProfileUseCase getProfileUseCase;
  final UpdateProfileUseCase updateProfileUseCase;
  final LogoutUseCase logoutUseCase;
  final DeleteProfileUseCase deleteProfileUseCase;

  ProfileBloc({
    required this.getProfileUseCase,
    required this.updateProfileUseCase,
    required this.logoutUseCase,
    required this.deleteProfileUseCase,
  }) : super(const ProfileInitial()) {
    on<GetProfileEvent>(_onGetProfile);
    on<RefreshProfileEvent>(_onRefreshProfile);
    on<UpdateProfileEvent>(_onUpdateProfile);
    on<LogoutEvent>(_onLogout);
    on<DeleteProfileEvent>(_onDeleteProfile);
    on<ResetProfileEvent>((_, emit) => emit(const ProfileInitial()));
  }

  ///Get Profile:-
  Future<void> _onGetProfile(
      GetProfileEvent event, Emitter<ProfileState> emit) async {
    emit(const ProfileLoading());

    final result = await getProfileUseCase();

    result.fold(
      (failure) => emit(ProfileFailure(_mapFailureToMessage(failure))),
      (profile) => emit(ProfileLoaded(profile)),
    );
  }

  Future<void> _onRefreshProfile(
      RefreshProfileEvent event, Emitter<ProfileState> emit) async {
    final result = await getProfileUseCase();

    result.fold(
      (failure) => emit(ProfileFailure(_mapFailureToMessage(failure))),
      (profile) => emit(ProfileLoaded(profile)),
    );
  }

  ///Update Profile:-
  Future<void> _onUpdateProfile(
    UpdateProfileEvent event,
    Emitter<ProfileState> emit,
  ) async {
    final currentProfile = event.profile;
    emit(ProfileUpdating(currentProfile));

    final result = await updateProfileUseCase(event.profile);

    await result.fold(
      (failure) async {
        emit(ProfileUpdateFailure(failure.message, currentProfile));
      },
      (_) async {
        final refresh = await getProfileUseCase();

        refresh.fold(
          (failure) =>
              emit(ProfileUpdateFailure(failure.message, currentProfile)),
          (profile) {
            emit(ProfileUpdateSuccess(profile));
            emit(ProfileLoaded(profile));
          },
        );
      },
    );
  }

  Future<void> _onLogout(LogoutEvent event, Emitter<ProfileState> emit) async {
    emit(const ProfileLoggingOut());
    await AppAnalyticsService.instance.flush();
    final result = await logoutUseCase();
    if (result.isLeft()) {
      final failure = result.fold((f) => f, (_) => null)!;
      emit(ProfileFailure(_mapFailureToMessage(failure)));
    } else {
      await SessionLifecycleManager.instance
          .endSession(reason: SessionEndReason.logout);
      emit(const ProfileLoggedOut());
    }
  }

  ///Delete Profile:-
  Future<void> _onDeleteProfile(
    DeleteProfileEvent event,
    Emitter<ProfileState> emit,
  ) async {
    emit(ProfileDeleting());

    final result = await deleteProfileUseCase(
      reason: event.reason,
      note: event.note,
    );

    await result.fold(
      (failure) async {
        emit(ProfileFailure(_mapFailureToMessage(failure)));
      },
      (response) async {
        if (response.success == true) {
          await SessionLifecycleManager.instance
              .endSession(reason: SessionEndReason.accountDeleted);

          emit(ProfileDeleted(
            response.message ?? "Profile deleted successfully",
          ));
        } else {
          emit(ProfileFailure(
            response.message ?? "Failed to delete profile",
          ));
        }
      },
    );
  }

  String _mapFailureToMessage(Failure failure) {
    if (failure is NetworkFailure) {
      return failure.message;
    } else if (failure is ServerFailure) {
      return failure.message;
    } else {
      return 'An unexpected error occurred';
    }
  }
}
