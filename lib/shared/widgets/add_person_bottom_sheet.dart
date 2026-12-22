import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/app_sizes.dart';
import 'package:tressy/core/utils/validators.dart';
import 'package:tressy/features/booking_confirmation/presentation/bloc/guest_bloc.dart';
import 'package:tressy/features/booking_confirmation/presentation/bloc/guest_event.dart';
import 'package:tressy/shared/widgets/custom_toast.dart';
import 'package:tressy/features/profile/presentation/widgets/account_ui_components.dart';
import 'package:tressy/shared/widgets/primary_button.dart';

class AddPersonResult {
  final String fullName;
  final int age;
  final String gender; // 'Male' | 'Female'
  final String? phone; // will include +91 prefix if provided

  AddPersonResult({
    required this.fullName,
    required this.age,
    required this.gender,
    this.phone,
  });
}

Future<void> showAddPersonBottomSheet(
  BuildContext context,
) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      final viewInsets = MediaQuery.of(ctx).viewInsets;
      return BlocProvider.value(
        value: context.read<GuestBloc>(),
        child: Padding(
          padding: EdgeInsets.only(bottom: viewInsets.bottom),
          child: const _AddPersonBottomSheet(),
        ),
      );
    },
  );
}

class _AddPersonBottomSheet extends StatefulWidget {
  const _AddPersonBottomSheet();

  @override
  State<_AddPersonBottomSheet> createState() => _AddPersonBottomSheetState();
}

class _AddPersonBottomSheetState extends State<_AddPersonBottomSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _ageCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  String _gender = 'Male'; // default
  bool _showErrors = false; // Only show errors after submit attempt

  @override
  void dispose() {
    _nameCtrl.dispose();
    _ageCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    setState(() {
      _showErrors = true; // Enable error display on submit
    });

    if (!(_formKey.currentState?.validate() ?? false)) return;

    final ageText = _ageCtrl.text.trim();
    final int age = int.parse(ageText); // Now required, so safe to parse

    final phoneText = _phoneCtrl.text.trim();
    final cleanPhone = Validators.normalizeIndianMobile(phoneText);
    if (cleanPhone == null) return;
    final String name = _nameCtrl.text.trim();

    final gender = Validators.normalizeGender(_gender);
    if (gender == null) return;

    // Trigger API call via BLoC
    context.read<GuestBloc>().add(
          AddGuestEvent(
            name: name,
            gender: gender,
            age: age,
            phone: cleanPhone,
          ),
        );

    // Close the bottom sheet
    Navigator.of(context).pop();

    // Show loading message
    CustomToast.showInfo(context, 'Adding $name...');
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: isDarkMode ? AppColors.surfaceDark : AppColors.surface,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(AppSizes.radiusXL),
          topRight: Radius.circular(AppSizes.radiusXL),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            AppSizes.paddingL,
            AppSizes.paddingL,
            AppSizes.paddingL,
            AppSizes.paddingXL,
          ),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // grab handle
                Center(
                  child: Container(
                    width: 48,
                    height: 4,
                    decoration: BoxDecoration(
                      color:
                          isDarkMode ? AppColors.borderDark : AppColors.border,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                SizedBox(height: AppSizes.spaceL),

                // title
                Text(
                  'Add a new person',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: isDarkMode
                            ? AppColors.textPrimaryDark
                            : AppColors.textPrimary,
                      ),
                ),
                SizedBox(height: AppSizes.spaceL),

                // card-style inputs
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _LabeledTextField(
                      label: 'Full name',
                      controller: _nameCtrl,
                      hintText: 'Enter full name',
                      textInputAction: TextInputAction.next,
                      showErrors: _showErrors,
                      validator: (v) {
                        if ((v ?? '').trim().isEmpty) {
                          return 'Full name is required';
                        }
                        return null;
                      },
                    ),
                    SizedBox(height: AppSizes.space),

                    _LabeledTextField(
                      label: 'Age',
                      controller: _ageCtrl,
                      hintText: 'Enter age',
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.next,
                      showErrors: _showErrors,
                      validator: (v) {
                        final t = (v ?? '').trim();
                        if (t.isEmpty) {
                          return 'Age is required';
                        }
                        final parsed = int.tryParse(t);
                        if (parsed == null || parsed <= 0 || parsed > 120) {
                          return 'Enter a valid age';
                        }
                        return null;
                      },
                    ),
                    SizedBox(height: AppSizes.space),

                    // Gender
                    Row(
                      children: [
                        Expanded(
                          child: _GenderChip(
                            label: 'Male',
                            selected: _gender == 'Male',
                            onTap: () => setState(() => _gender = 'Male'),
                          ),
                        ),
                        SizedBox(width: AppSizes.spaceM),
                        Expanded(
                          child: _GenderChip(
                            label: 'Female',
                            selected: _gender == 'Female',
                            onTap: () => setState(() => _gender = 'Female'),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: AppSizes.space),

                    // Phone number
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _phoneCtrl,
                      builder: (context, value, _) {
                        final t = value.text.trim();
                        final err = !_showErrors
                            ? null
                            : (t.isEmpty
                                ? 'Phone number is required'
                                : (!Validators.isValidIndianMobile(t)
                                    ? 'Enter a valid 10-digit mobile number'
                                    : null));
                        return AccountFloatingField(
                          label: 'Phone number',
                          controller: _phoneCtrl,
                          hintText: '10-digit mobile number',
                          prefixText: '+91  ',
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.done,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(10),
                          ],
                          errorText: err,
                          borderColor: isDarkMode
                              ? AppColors.borderDark
                              : const Color(0xFFDDE2EA),
                          textPrimary: isDarkMode
                              ? AppColors.textPrimaryDark
                              : AccountTokens.darkCard,
                          textMuted: AccountTokens.mutedText,
                        );
                      },
                    ),
                  ],
                ),

                SizedBox(height: AppSizes.spaceXL),

                PrimaryButton(
                  text: 'Add a person',
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LabeledTextField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String? hintText;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final bool showErrors;

  const _LabeledTextField({
    required this.label,
    required this.controller,
    this.hintText,
    this.validator,
    this.keyboardType,
    this.textInputAction,
    this.showErrors = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final error = showErrors ? validator?.call(value.text) : null;
        return AccountFloatingField(
          label: label,
          controller: controller,
          hintText: hintText ?? '',
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          errorText: (error != null && error.isNotEmpty) ? error : null,
          borderColor:
              isDarkMode ? AppColors.borderDark : const Color(0xFFDDE2EA),
          textPrimary: isDarkMode
              ? AppColors.textPrimaryDark
              : AccountTokens.darkCard,
          textMuted: AccountTokens.mutedText,
        );
      },
    );
  }
}

class _GenderChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _GenderChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AccountGenderPill(
      label: label,
      icon: label == 'Male' ? Icons.male_rounded : Icons.female_rounded,
      selected: selected,
      onTap: onTap,
    );
  }
}
