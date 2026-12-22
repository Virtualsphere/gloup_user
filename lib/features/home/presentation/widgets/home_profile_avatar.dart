import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/core/constants/app_sizes.dart';
import 'package:tressy/core/constants/enums.dart';
import 'package:tressy/core/router/route_names.dart';
import 'package:tressy/core/utils/local_storage_service.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_state.dart';
import 'package:tressy/features/widgets/custom_image.dart';

class HomeProfileAvatar extends StatelessWidget {
  const HomeProfileAvatar({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProfileBloc, ProfileState>(
      builder: (context, state) {
        final profilePicUrl = switch (state) {
          ProfileLoaded(:final profile) => profile.fullProfilePicUrl,
          ProfileUpdating(:final profile) => profile.fullProfilePicUrl,
          ProfileUpdateSuccess(:final profile) => profile.fullProfilePicUrl,
          ProfileUpdateFailure(:final profile) => profile.fullProfilePicUrl,
          _ => '',
        };

        final firstName = switch (state) {
          ProfileLoaded(:final profile) => profile.firstname,
          ProfileUpdating(:final profile) => profile.firstname,
          ProfileUpdateSuccess(:final profile) => profile.firstname,
          ProfileUpdateFailure(:final profile) => profile.firstname,
          _ => '',
        }
            .trim();
        final initial =
            firstName.isEmpty ? '' : firstName.substring(0, 1).toUpperCase();

        final showPhoto =
            LocalStorageService.isLoggedIn && profilePicUrl.isNotEmpty;

        return InkWell(
          onTap: () => context.goNamed(RouteNames.personalProfile),
          borderRadius: BorderRadius.circular(AppSizes.radiusCircular),
          child: Container(
            width: 40,
            height: 40,
            clipBehavior: Clip.hardEdge,
            // Figma: 40x40 dark circle with the first initial.
            decoration: const BoxDecoration(
              color: HomeDesignTokens.textPrimary,
              shape: BoxShape.circle,
            ),
            child: showPhoto
                ? CustomNetworkImage(
                    imageUrl: profilePicUrl,
                    imageType: ImageType.profilepic,
                  )
                : Center(
                    child: initial.isNotEmpty && LocalStorageService.isLoggedIn
                        ? Text(
                            initial,
                            style: GoogleFonts.inter(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          )
                        : Icon(
                            Icons.person,
                            color: Colors.white,
                            size: AppSizes.iconS,
                          ),
                  ),
          ),
        );
      },
    );
  }
}
