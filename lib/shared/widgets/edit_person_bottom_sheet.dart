import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/app_sizes.dart';
import 'package:tressy/core/utils/validators.dart';
import 'package:tressy/features/profile/presentation/widgets/account_ui_components.dart';
import 'package:tressy/shared/widgets/primary_button.dart';

class EditPersonResult {
  final String fullName;
  final int age;
  final String gender;
  final String? phone;

  EditPersonResult({
    required this.fullName,
    required this.age,
    required this.gender,
    this.phone,
  });
}

Future<void> showEditPersonBottomSheet(
  BuildContext context, {
  required String initialName,
  required int initialAge,
  required String initialGender,
  String? initialPhone,
  required void Function(EditPersonResult result) onSave,
}) async {
  final result = await showModalBottomSheet<EditPersonResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _EditPersonBottomSheet(
      initialName: initialName,
      initialAge: initialAge,
      initialGender: initialGender,
      initialPhone: initialPhone,
    ),
  );

  if (result != null) {
    onSave(result);
  }
}

class _EditPersonBottomSheet extends StatefulWidget {
  final String initialName;
  final int initialAge;
  final String initialGender;
  final String? initialPhone;

  const _EditPersonBottomSheet({
    required this.initialName,
    required this.initialAge,
    required this.initialGender,
    this.initialPhone,
  });

  @override
  State<_EditPersonBottomSheet> createState() => _EditPersonBottomSheetState();
}

class _EditPersonBottomSheetState extends State<_EditPersonBottomSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _ageCtrl;
  late final TextEditingController _phoneCtrl;

  late String _gender;
  bool _showErrors = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initialName);
    _ageCtrl = TextEditingController(text: widget.initialAge.toString());
    _gender = Validators.normalizeGender(widget.initialGender) ?? 'Male';

    // Remove +91 prefix / normalize for editing
    String phoneNumber = widget.initialPhone ?? '';
    final cleanInitialPhone = Validators.normalizeIndianMobile(phoneNumber);
    if (cleanInitialPhone != null) {
      phoneNumber = cleanInitialPhone;
    } else if (phoneNumber.startsWith('+91')) {
      phoneNumber = phoneNumber.substring(3).trim();
    }
    _phoneCtrl = TextEditingController(text: phoneNumber);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _ageCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    setState(() {
      _showErrors = true;
    });

    if (!(_formKey.currentState?.validate() ?? false)) return;

    final ageText = _ageCtrl.text.trim();
    final int age = int.parse(ageText);

    final phoneText = _phoneCtrl.text.trim();
    final cleanPhone = Validators.normalizeIndianMobile(phoneText);
    if (cleanPhone == null) return;

    final gender = Validators.normalizeGender(_gender);
    if (gender == null) return;

    Navigator.of(context).pop(
      EditPersonResult(
        fullName: _nameCtrl.text.trim(),
        age: age,
        gender: gender,
        phone: cleanPhone,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final bottomPadding = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      padding: EdgeInsets.only(bottom: bottomPadding),
      decoration: BoxDecoration(
        color: isDarkMode ? AppColors.surfaceDark : AppColors.surface,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSizes.radiusXL),
        ),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(AppSizes.paddingL),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Top center handle indicator
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: EdgeInsets.only(bottom: AppSizes.paddingM),
                    decoration: BoxDecoration(
                      color:
                          isDarkMode ? AppColors.borderDark : AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Text(
                  'Edit profile',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                SizedBox(height: AppSizes.spaceL),

                // Form fields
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
                    SizedBox(height: AppSizes.spaceM),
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
                    SizedBox(height: AppSizes.spaceM),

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
                        SizedBox(width: AppSizes.spaceS),
                        Expanded(
                          child: _GenderChip(
                            label: 'Female',
                            selected: _gender == 'Female',
                            onTap: () => setState(() => _gender = 'Female'),
                          ),
                        ),
                      ],
                    ),

                    SizedBox(height: AppSizes.spaceM),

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
                  text: 'Save changes',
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
