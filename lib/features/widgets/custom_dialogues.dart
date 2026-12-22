import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/app_icons.dart';
import 'package:tressy/core/constants/cancellation_policy.dart';
import 'package:tressy/core/constants/text_styles.dart';
import 'package:tressy/core/constants/themes.dart';
import 'package:tressy/features/widgets/custom_button.dart';

class CustomDialogues {
  static String formatConfirmQuestion(String title) {
    final trimmed = title.trim();
    final lower = trimmed.toLowerCase();
    if (lower == 'logout' || lower == 'log out') {
      return 'Are you sure you want to log out?';
    }
    if (lower == 'delete account') {
      return 'Are you sure you want to delete your account?';
    }
    final normalized = trimmed.isEmpty
        ? 'continue'
        : '${trimmed[0].toLowerCase()}${trimmed.substring(1)}';
    final withQuestionMark =
        normalized.endsWith('?') ? normalized : '$normalized?';
    return 'Are you sure you want to $withQuestionMark';
  }

  static String formatConfirmButtonLabel(String title, [String? explicit]) {
    if (explicit != null && explicit.trim().isNotEmpty) return explicit.trim();
    final lower = title.trim().toLowerCase();
    if (lower == 'logout' || lower == 'log out') return 'Log out';
    if (lower == 'delete account') return 'Delete account';
    if (lower.startsWith('delete')) return 'Delete';
    return 'Confirm';
  }

  static Future<dynamic> showCancelDialogue(
    BuildContext context, {
    required String title,
    required VoidCallback submitOnTap,
    String? confirmText,
  }) async {
    final question = formatConfirmQuestion(title);
    final confirmLabel = formatConfirmButtonLabel(title, confirmText);
    return showDialog(
      context: context,
      useRootNavigator: false,
      barrierDismissible: false,
      builder: (context) {
        final isDarkMode = Theme.of(context).brightness == Brightness.dark;
        if (Platform.isIOS) {
          return CupertinoAlertDialog(
            title: HeaderTextBlack(
              title: question,
              fontSize: 16,
              fontWeight: FontWeight.w400,
            ),
            actions: [
              CupertinoButton(
                child: HeaderTextBlack(
                  title: 'Not Now',
                  fontSize: 16,
                  fontWeight: FontWeight.w400,
                ),
                onPressed: () => Navigator.pop(context),
              ),
              CupertinoButton(
                onPressed: submitOnTap,
                child: BodyTextColors(
                  title: confirmLabel,
                  fontSize: 16,
                  color: isDarkMode
                      ? AppColors.primaryDarkTheme
                      : AppColors.primary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          );
        } else {
          return Dialog(
            backgroundColor: isDarkMode
                ? AppColors.surfaceDark
                : AppColors.scaffoldBackground,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            insetPadding: EdgeInsets.symmetric(horizontal: 15),
            child: Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * .9,
              ),
              padding: EdgeInsets.all(20),
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    HeaderTextBlack(
                      title: question,
                      fontSize: 16,
                      fontWeight: FontWeight.w400,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Divider(
                        color: isDarkMode
                            ? AppColors.dividerDark
                            : AppColors.borderColor,
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => Navigator.pop(context),
                            child: Container(
                              height: 56,
                              decoration: Themes.borderDecoration(
                                isDark: isDarkMode,
                              ),
                              child: Center(
                                child: HeaderTextBlack(
                                  title: 'Not Now',
                                  fontSize: 16,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: 15),
                        Expanded(
                          child: CustomFullButton(
                            title: confirmLabel,
                            onTap: submitOnTap,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        }
      },
    );
  }

  static Future<dynamic> showNotAllowedCancelDialogue(
    BuildContext context, {
    String title = 'Cancel Booking',
  }) async {
    return showDialog(
      context: context,
      useRootNavigator: false,
      barrierDismissible: false,
      builder: (context) {
        final isDarkMode = Theme.of(context).brightness == Brightness.dark;
        final messageColor = isDarkMode
            ? AppColors.textSecondaryDark
            : AppColors.textSecondary;
        if (Platform.isIOS) {
          return CupertinoAlertDialog(
            content: Container(
              padding: EdgeInsets.all(20),
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    SvgPicture.asset(AppIcons.cancelNotAllowed),
                    HeaderTextBlack(
                      title: 'Cancellation not allowed',
                      fontSize: 20,
                      fontWeight: FontWeight.w400,
                    ),
                    SizedBox(height: 15),
                    Center(
                      child: BodyTextColors(
                        title: CancellationPolicy.cancellationDeadlineMessage,
                        fontSize: 14,
                        fontWeight: FontWeight.w300,
                        color: messageColor,
                        textAlign: TextAlign.center,
                      ),
                    )
                  ],
                ),
              ),
            ),
          );
        } else {
          return Dialog(
            backgroundColor:
                isDarkMode ? AppColors.surfaceDark : AppColors.background,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            insetPadding: EdgeInsets.symmetric(horizontal: 15),
            child: Container(
              padding: EdgeInsets.all(20),
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    SvgPicture.asset(AppIcons.cancelNotAllowed),
                    HeaderTextBlack(
                      title: 'Cancellation not allowed',
                      fontSize: 20,
                      fontWeight: FontWeight.w400,
                    ),
                    SizedBox(height: 15),
                    Center(
                      child: BodyTextColors(
                        title: CancellationPolicy.cancellationDeadlineMessage,
                        fontSize: 14,
                        fontWeight: FontWeight.w300,
                        color: messageColor,
                        textAlign: TextAlign.center,
                      ),
                    )
                  ],
                ),
              ),
            ),
          );
        }
      },
    );
  }

  static Future<void> showLoadingDialogue(BuildContext context) async {
    return showDialog(
      context: context,
      useRootNavigator: false,
      barrierDismissible: false,
      builder: (context) {
        final isDarkMode = Theme.of(context).brightness == Brightness.dark;
        if (Platform.isIOS) {
          return CupertinoAlertDialog(
            content: CupertinoActivityIndicator(
              radius: 15,
              color:
                  isDarkMode ? AppColors.primaryDarkTheme : AppColors.primary,
            ),
          );
        } else {
          return PopScope(
            canPop: false,
            child: Dialog(
              backgroundColor: Colors.transparent,
              child: ButtonProgressBar(),
            ),
          );
        }
      },
    );
  }

  static Future<dynamic> showLocationPermissionDialogue(
    BuildContext context, {
    required VoidCallback onOpenSettings,
  }) async {
    return showDialog(
      context: context,
      useRootNavigator: false,
      barrierDismissible: true,
      builder: (context) {
        final isDarkMode = Theme.of(context).brightness == Brightness.dark;
        final messageColor = isDarkMode
            ? AppColors.textSecondaryDark
            : AppColors.textSecondary;
        if (Platform.isIOS) {
          return CupertinoAlertDialog(
            title: HeaderTextBlack(
              title: 'Location Permission Required',
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
            content: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: BodyTextColors(
                title:
                    'To find nearby salons and provide personalized recommendations, please enable location access in Settings.',
                fontSize: 14,
                fontWeight: FontWeight.w400,
                color: messageColor,
                textAlign: TextAlign.center,
              ),
            ),
            actions: [
              CupertinoButton(
                child: HeaderTextBlack(
                  title: 'Cancel',
                  fontSize: 16,
                  fontWeight: FontWeight.w400,
                ),
                onPressed: () => Navigator.pop(context),
              ),
              CupertinoButton(
                onPressed: () {
                  Navigator.pop(context);
                  onOpenSettings();
                },
                child: BodyTextColors(
                  title: 'Open Settings',
                  fontSize: 16,
                  color: isDarkMode
                      ? AppColors.primaryDarkTheme
                      : AppColors.primary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          );
        } else {
          return Dialog(
            backgroundColor:
                isDarkMode ? AppColors.surfaceDark : AppColors.background,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
            insetPadding: EdgeInsets.symmetric(horizontal: 15),
            child: Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * .9,
              ),
              padding: EdgeInsets.all(20),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    HeaderTextBlack(
                      title: 'Location Permission Required',
                      fontSize: 18,
                      fontWeight: FontWeight.w500,
                    ),
                    SizedBox(height: 15),
                    BodyTextColors(
                      title:
                          'To find nearby salons and provide personalized recommendations, please enable location access in Settings.',
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                      color: messageColor,
                      textAlign: TextAlign.center,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Divider(
                        color: isDarkMode
                            ? AppColors.dividerDark
                            : AppColors.borderColor,
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => Navigator.pop(context),
                            child: Container(
                              height: 56,
                              decoration: Themes.borderDecoration(
                                isDark: isDarkMode,
                              ),
                              child: Center(
                                child: HeaderTextBlack(
                                  title: 'Cancel',
                                  fontSize: 16,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: 15),
                        Expanded(
                          child: CustomFullButton(
                            title: 'Open Settings',
                            onTap: () {
                              Navigator.pop(context);
                              onOpenSettings();
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        }
      },
    );
  }
}
