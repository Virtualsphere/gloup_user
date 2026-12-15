import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/utils/local_storage_service.dart';
import 'package:tressy/core/utils/validators.dart';
import 'package:tressy/features/profile/domain/entities/profile_entity.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_event.dart';
import 'package:tressy/features/profile/presentation/bloc/profile_state.dart';
import 'package:tressy/features/profile/presentation/widgets/account_ui_components.dart';
import 'package:tressy/features/widgets/custom_image.dart';
import 'package:tressy/shared/widgets/custom_toast.dart';

final _editProfileEmailRegex = RegExp(r'^[\w\-.]+@([\w-]+\.)+[\w-]{2,4}$');

/// Figma section `10 · Account, wallet & support` — `15 Edit profile` (node `43-2`).
class MyProfile extends StatefulWidget {
  const MyProfile({super.key});

  @override
  State<MyProfile> createState() => _MyProfileState();
}

class _MyProfileState extends State<MyProfile> {
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _mobileController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _dobController = TextEditingController();
  final TextEditingController _anniversaryController = TextEditingController();

  final FocusNode _mobileFocus = FocusNode();
  final FocusNode _emailFocus = FocusNode();
  final ValueNotifier<File?> _profileImageNotifier = ValueNotifier(null);

  String _selectedGender = '';
  int? _calculatedAge;
  bool _mobileEditable = false;

  String _initialFullName = '';
  String _initialMobile = '';
  String _initialEmail = '';
  String _initialDob = '';
  String _initialAnniversary = '';
  String _initialGender = '';

  @override
  void initState() {
    super.initState();
    final state = context.read<ProfileBloc>().state;
    final profile = _profileFromState(state);
    if (profile != null) {
      _fillFields(profile);
    }
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _mobileController.dispose();
    _emailController.dispose();
    _dobController.dispose();
    _anniversaryController.dispose();
    _mobileFocus.dispose();
    _emailFocus.dispose();
    _profileImageNotifier.dispose();
    super.dispose();
  }

  ProfileEntity? _profileFromState(ProfileState state) {
    if (state is ProfileLoaded) return state.profile;
    if (state is ProfileUpdating) return state.profile;
    if (state is ProfileUpdateSuccess) return state.profile;
    if (state is ProfileUpdateFailure) return state.profile;
    return null;
  }

  void _fillFields(ProfileEntity profile) {
    _fullNameController.text = profile.fullName;
    _mobileController.text =
        profile.phone > 0 ? profile.phone.toString() : '';
    _emailController.text = profile.email.trim();
    _dobController.text =
        profile.dateOfBirth.trim().replaceAll('-', '/');
    _anniversaryController.text = LocalStorageService.getAnniversary(profile.id);

    final rawGender = profile.gender.trim();
    if (rawGender.isNotEmpty) {
      final norm = rawGender[0].toUpperCase() + rawGender.substring(1).toLowerCase();
      _selectedGender = (norm == 'Male' || norm == 'Female') ? norm : '';
    } else {
      _selectedGender = '';
    }

    _initialFullName = _fullNameController.text;
    _initialMobile = _mobileController.text;
    _initialEmail = _emailController.text;
    _initialDob = _dobController.text;
    _initialAnniversary = _anniversaryController.text;
    _initialGender = _selectedGender;
    _profileImageNotifier.value = null;
    _mobileEditable = false;
  }

  bool get _hasChanges {
    return _profileImageNotifier.value != null ||
        _fullNameController.text.trim() != _initialFullName ||
        _mobileController.text.trim() != _initialMobile ||
        _emailController.text.trim() != _initialEmail ||
        _dobController.text.trim() != _initialDob ||
        _anniversaryController.text.trim() != _initialAnniversary ||
        _selectedGender != _initialGender;
  }

  bool get _isFormValid {
    if (_fullNameController.text.trim().isEmpty) return false;
    if (!Validators.isValidGender(_selectedGender)) return false;
    final mobileDigits = _mobileController.text.trim();
    if (mobileDigits.isNotEmpty &&
        Validators.normalizeIndianMobile(mobileDigits) == null) {
      return false;
    }
    final email = _emailController.text.trim();
    if (email.isNotEmpty && !_editProfileEmailRegex.hasMatch(email)) {
      return false;
    }
    return true;
  }

  String _formattedMobileDisplay(String digits) {
    final clean = digits.replaceAll(RegExp(r'\D'), '');
    if (clean.length == 10) {
      return '+91 ${clean.substring(0, 5)} ${clean.substring(5)}';
    }
    return clean.isEmpty ? 'Add mobile number' : '+91 $clean';
  }

  Future<void> _pickPhoto() async {
    final picker = ImagePicker();
    await CustomImagePicker.showImagePicker(
      context,
      cameraOnTap: () async {
        Navigator.pop(context);
        final file = await picker.pickImage(source: ImageSource.camera);
        if (file == null) return;
        final cropped = await CustomImageCropper.cropImage(
          file.path,
          isProfile: true,
        );
        if (cropped != null && mounted) {
          setState(() => _profileImageNotifier.value = File(cropped.path));
        }
      },
      galleryOnTap: () async {
        Navigator.pop(context);
        final file = await picker.pickImage(source: ImageSource.gallery);
        if (file == null) return;
        final cropped = await CustomImageCropper.cropImage(
          file.path,
          isProfile: true,
        );
        if (cropped != null && mounted) {
          setState(() => _profileImageNotifier.value = File(cropped.path));
        }
      },
    );
  }

  Future<void> _pickDateFor(
    TextEditingController controller, {
    bool isDob = false,
  }) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: isDob ? DateTime(now.year - 24, now.month, now.day) : now,
      firstDate: DateTime(1920),
      lastDate: DateTime(now.year + 1),
    );
    if (picked == null || !mounted) return;
    setState(() {
      controller.text = DateFormat('dd/MM/yyyy').format(picked);
      if (isDob) {
        int age = now.year - picked.year;
        if (now.month < picked.month ||
            (now.month == picked.month && now.day < picked.day)) {
          age--;
        }
        _calculatedAge = age;
      }
    });
  }

  Future<void> _onUpdateProfile(ProfileEntity? currentProfile) async {
    if (currentProfile == null) return;

    final gender = Validators.normalizeGender(_selectedGender);
    if (gender == null) {
      CustomToast.showError(context, 'Please select Male or Female.');
      return;
    }

    final email = _emailController.text.trim();
    if (email.isNotEmpty && !_editProfileEmailRegex.hasMatch(email)) {
      CustomToast.showError(context, 'Please enter a valid email address.');
      return;
    }

    final mobileRaw = _mobileController.text.trim();
    int? parsedPhone = currentProfile.phone;
    if (mobileRaw.isNotEmpty) {
      final cleanMobile = Validators.normalizeIndianMobile(mobileRaw);
      if (cleanMobile == null) {
        CustomToast.showError(
          context,
          'Please enter a valid 10-digit mobile number.',
        );
        return;
      }
      parsedPhone = int.tryParse(cleanMobile);
    }

    final nameParts = _fullNameController.text
        .trim()
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .toList();
    final firstname = nameParts.isNotEmpty ? nameParts.first : '';
    final lastname = nameParts.length > 1 ? nameParts.skip(1).join(' ') : '';

    await LocalStorageService.setAnniversary(
      currentProfile.id,
      _anniversaryController.text.trim(),
    );

    final updated = currentProfile.copyWith(
      firstname: firstname,
      lastname: lastname,
      email: email,
      phone: parsedPhone,
      age: _calculatedAge ?? currentProfile.age,
      dateOfBirth: _dobController.text.trim(),
      gender: gender,
      profilePic:
          _profileImageNotifier.value?.path ?? currentProfile.profilePic,
    );

    if (!mounted) return;
    context.read<ProfileBloc>().add(UpdateProfileEvent(updated));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.backgroundDark : Colors.white;
    final textPrimary =
        isDark ? AppColors.textPrimaryDark : AccountTokens.darkCard;
    final textMuted =
        isDark ? AppColors.textSecondaryDark : AccountTokens.mutedText;
    final borderColor = isDark ? AppColors.borderDark : const Color(0xFFDDE2EA);

    return BlocConsumer<ProfileBloc, ProfileState>(
      listener: (context, state) {
        if (state is ProfileLoaded) {
          _fillFields(state.profile);
        } else if (state is ProfileUpdateSuccess) {
          _fillFields(state.profile);
          CustomToast.showSuccess(context, 'Profile updated successfully');
        } else if (state is ProfileUpdateFailure) {
          CustomToast.showError(context, state.message);
        }
      },
      builder: (context, state) {
        if (state is ProfileLoading) {
          return Scaffold(
            backgroundColor: bg,
            body: const Column(
              children: [
                AccountTopBar(title: 'Edit profile'),
                Expanded(child: Center(child: CircularProgressIndicator())),
              ],
            ),
          );
        }

        if (state is ProfileFailure) {
          return Scaffold(
            backgroundColor: bg,
            body: Column(
              children: [
                const AccountTopBar(title: 'Edit profile'),
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            state.message,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: textMuted),
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton(
                            onPressed: () => context
                                .read<ProfileBloc>()
                                .add(const GetProfileEvent()),
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        final profile = _profileFromState(state);
        final isUpdating = state is ProfileUpdating;
        final canSubmit = _isFormValid && _hasChanges && !isUpdating;

        return Scaffold(
          backgroundColor: bg,
          body: Column(
            children: [
              const AccountTopBar(title: 'Edit profile'),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Centered Avatar + Change photo
                      Center(
                        child: Column(
                          children: [
                            ValueListenableBuilder<File?>(
                              valueListenable: _profileImageNotifier,
                              builder: (context, pickedFile, _) {
                                if (pickedFile != null) {
                                  return ClipOval(
                                    child: Image.file(
                                      pickedFile,
                                      width: 72,
                                      height: 72,
                                      fit: BoxFit.cover,
                                    ),
                                  );
                                }
                                return AccountAvatar(
                                  name: _fullNameController.text.isNotEmpty
                                      ? _fullNameController.text
                                      : (profile?.fullName ?? 'U'),
                                  imageUrl: profile?.fullProfilePicUrl ?? '',
                                  size: 72,
                                  fontSize: 28,
                                );
                              },
                            ),
                            const SizedBox(height: 10),
                            TextButton(
                              onPressed: _pickPhoto,
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Text(
                                'Change photo',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: AccountTokens.linkBlue,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),

                      // Full name
                      _FloatingLabelField(
                        label: 'Full name',
                        controller: _fullNameController,
                        hintText: 'Enter your full name',
                        borderColor: borderColor,
                        textPrimary: textPrimary,
                        textMuted: textMuted,
                        keyboardType: TextInputType.name,
                        onChanged: (_) => setState(() {}),
                      ),

                      const SizedBox(height: 18),

                      // Mobile number + inline CHANGE
                      _mobileEditable
                          ? _FloatingLabelField(
                              label: 'Mobile number',
                              controller: _mobileController,
                              focusNode: _mobileFocus,
                              hintText: '10-digit mobile number',
                              borderColor: borderColor,
                              textPrimary: textPrimary,
                              textMuted: textMuted,
                              keyboardType: TextInputType.phone,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(10),
                              ],
                              suffix: TextButton(
                                onPressed: () =>
                                    setState(() => _mobileEditable = false),
                                child: const Text(
                                  'DONE',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AccountTokens.linkBlue,
                                  ),
                                ),
                              ),
                              onChanged: (_) => setState(() {}),
                            )
                          : InputDecorator(
                              decoration: _outlinedDecoration(
                                label: 'Mobile number',
                                borderColor: borderColor,
                                textMuted: textMuted,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      _formattedMobileDisplay(
                                        _mobileController.text,
                                      ),
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w500,
                                        color: textPrimary,
                                      ),
                                    ),
                                  ),
                                  InkWell(
                                    onTap: () {
                                      setState(() => _mobileEditable = true);
                                      WidgetsBinding.instance
                                          .addPostFrameCallback((_) {
                                        if (mounted) {
                                          _mobileFocus.requestFocus();
                                        }
                                      });
                                    },
                                    child: const Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 4,
                                        vertical: 2,
                                      ),
                                      child: Text(
                                        'CHANGE',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: AccountTokens.linkBlue,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                      const SizedBox(height: 20),

                      // Gender * + Male/Female pills
                      RichText(
                        text: TextSpan(
                          text: 'Gender ',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          ),
                          children: const [
                            TextSpan(
                              text: '*',
                              style: TextStyle(
                                color: AccountTokens.requiredRed,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _GenderRadioPill(
                              label: 'Male',
                              icon: Icons.male_rounded,
                              selected: _selectedGender == 'Male',
                              onTap: () =>
                                  setState(() => _selectedGender = 'Male'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _GenderRadioPill(
                              label: 'Female',
                              icon: Icons.female_rounded,
                              selected: _selectedGender == 'Female',
                              onTap: () =>
                                  setState(() => _selectedGender = 'Female'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'We use this to show salons and services meant for you. You can switch anytime from Home.',
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.4,
                          color: textMuted,
                        ),
                      ),

                      const SizedBox(height: 20),
                      Divider(height: 1, thickness: 1, color: borderColor),
                      const SizedBox(height: 18),

                      // More about you
                      Text(
                        'More about you',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Optional · helps us send birthday and anniversary offers',
                        style: TextStyle(fontSize: 12, color: textMuted),
                      ),
                      const SizedBox(height: 16),

                      // Email address + inline ADD / CHANGE
                      _FloatingLabelField(
                        label: 'Email address',
                        controller: _emailController,
                        focusNode: _emailFocus,
                        hintText: 'Email address',
                        borderColor: borderColor,
                        textPrimary: textPrimary,
                        textMuted: textMuted,
                        keyboardType: TextInputType.emailAddress,
                        suffix: InkWell(
                          onTap: () => _emailFocus.requestFocus(),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 4,
                            ),
                            child: Text(
                              _emailController.text.trim().isEmpty
                                  ? 'ADD'
                                  : 'CHANGE',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AccountTokens.linkBlue,
                              ),
                            ),
                          ),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),

                      const SizedBox(height: 16),

                      // Date of birth
                      _FloatingLabelField(
                        label: 'Date of birth',
                        controller: _dobController,
                        hintText: 'Date of birth',
                        borderColor: borderColor,
                        textPrimary: textPrimary,
                        textMuted: textMuted,
                        readOnly: true,
                        onTap: () => _pickDateFor(_dobController, isDob: true),
                        suffix: Icon(
                          Icons.calendar_today_outlined,
                          size: 18,
                          color: textMuted,
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Anniversary
                      _FloatingLabelField(
                        label: 'Anniversary',
                        controller: _anniversaryController,
                        hintText: 'Anniversary',
                        borderColor: borderColor,
                        textPrimary: textPrimary,
                        textMuted: textMuted,
                        readOnly: true,
                        onTap: () => _pickDateFor(_anniversaryController),
                        suffix: Icon(
                          Icons.calendar_today_outlined,
                          size: 18,
                          color: textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Bottom Primary CTA
              Container(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                decoration: BoxDecoration(
                  color: bg,
                  border: Border(
                    top: BorderSide(
                      color: isDark
                          ? AppColors.borderDark
                          : AccountTokens.cardBorder,
                      width: 0.8,
                    ),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: canSubmit
                          ? () => _onUpdateProfile(profile)
                          : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isDark
                            ? AppColors.textPrimaryDark
                            : AccountTokens.darkCard,
                        foregroundColor:
                            isDark ? AccountTokens.darkCard : Colors.white,
                        disabledBackgroundColor:
                            AccountTokens.darkCard.withValues(alpha: 0.35),
                        disabledForegroundColor:
                            Colors.white.withValues(alpha: 0.7),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: isUpdating
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor:
                                    AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : const Text(
                              'Update profile',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  InputDecoration _outlinedDecoration({
    required String label,
    required Color borderColor,
    required Color textMuted,
    String? hintText,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hintText,
      floatingLabelBehavior: FloatingLabelBehavior.always,
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: textMuted,
      ),
      hintStyle: TextStyle(
        fontSize: 14,
        color: textMuted.withValues(alpha: 0.75),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: borderColor, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide:
            const BorderSide(color: AccountTokens.darkCard, width: 1.4),
      ),
    );
  }
}

class _FloatingLabelField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String hintText;
  final Color borderColor;
  final Color textPrimary;
  final Color textMuted;
  final FocusNode? focusNode;
  final bool readOnly;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final Widget? suffix;
  final VoidCallback? onTap;
  final ValueChanged<String>? onChanged;

  const _FloatingLabelField({
    required this.label,
    required this.controller,
    required this.hintText,
    required this.borderColor,
    required this.textPrimary,
    required this.textMuted,
    this.focusNode,
    this.readOnly = false,
    this.keyboardType,
    this.inputFormatters,
    this.suffix,
    this.onTap,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      readOnly: readOnly,
      onTap: onTap,
      onChanged: onChanged,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      style: TextStyle(
        fontSize: 14.5,
        fontWeight: FontWeight.w500,
        color: textPrimary,
      ),
      decoration: InputDecoration(
        labelText: label,
        hintText: hintText,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        labelStyle: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: textMuted,
        ),
        hintStyle: TextStyle(
          fontSize: 14,
          color: textMuted.withValues(alpha: 0.7),
        ),
        suffixIcon: suffix != null
            ? Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [suffix!],
                ),
              )
            : null,
        suffixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: borderColor, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide:
              const BorderSide(color: AccountTokens.darkCard, width: 1.4),
        ),
      ),
    );
  }
}

class _GenderRadioPill extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _GenderRadioPill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fill = selected
        ? (isDark ? const Color(0xFF1F2D3D) : AccountTokens.iceBg)
        : (isDark ? AppColors.surfaceDark : Colors.white);
    final border = selected
        ? (isDark ? Colors.white : AccountTokens.darkCard)
        : (isDark ? AppColors.borderDark : const Color(0xFFDDE2EA));
    final textColor =
        isDark ? AppColors.textPrimaryDark : AccountTokens.darkCard;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 18,
              color: selected ? textColor : AccountTokens.linkBlue,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: textColor,
                ),
              ),
            ),
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected
                      ? (isDark ? Colors.white : AccountTokens.darkCard)
                      : const Color(0xFFB5BEC9),
                  width: selected ? 1.6 : 1.2,
                ),
              ),
              padding: const EdgeInsets.all(3.5),
              child: selected
                  ? Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color:
                            isDark ? Colors.white : AccountTokens.darkCard,
                      ),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
