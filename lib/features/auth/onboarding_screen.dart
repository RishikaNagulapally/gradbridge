import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../core/widgets/custom_text_field.dart';
import '../../core/widgets/custom_button.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  UserRole? _selectedRole;
  final _formKey = GlobalKey<FormState>();
  final _collegeCtrl = TextEditingController();
  final _deptCtrl = TextEditingController();
  final _gradYearCtrl = TextEditingController();
  final _companyCtrl = TextEditingController();
  final _positionCtrl = TextEditingController();

  @override
  void dispose() {
    _collegeCtrl.dispose();
    _deptCtrl.dispose();
    _gradYearCtrl.dispose();
    _companyCtrl.dispose();
    _positionCtrl.dispose();
    super.dispose();
  }

  Future<void> _complete() async {
    if (_selectedRole == null) {
      _showError('Please select your role to continue.');
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    final success = await ref.read(authProvider.notifier).completeProfile(
          role: _selectedRole!,
          college: _collegeCtrl.text.trim(),
          department: _deptCtrl.text.trim().isNotEmpty
              ? _deptCtrl.text.trim()
              : null,
          graduationYear: _gradYearCtrl.text.trim().isNotEmpty
              ? _gradYearCtrl.text.trim()
              : null,
          currentCompany: _companyCtrl.text.trim().isNotEmpty
              ? _companyCtrl.text.trim()
              : null,
          currentPosition: _positionCtrl.text.trim().isNotEmpty
              ? _positionCtrl.text.trim()
              : null,
        );

    if (!success && mounted) {
      final error = ref.read(authProvider).error ?? 'Something went wrong.';
      _showError(error);
    }
  }

  void _showError(String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.error_outline_rounded,
                color: AppColors.error, size: 24),
            SizedBox(width: 10),
            Text('Oops!',
                style:
                    TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
          ],
        ),
        content: Text(message,
            style: const TextStyle(
                fontSize: 14,
                color: AppColors.textSecondary,
                height: 1.5)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK',
                style: TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final isLoading = authState.isLoading;
    final firebaseUser = authState.firebaseUser;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 32),

                // Welcome header with Google profile pic
                Row(
                  children: [
                    if (firebaseUser?.photoURL != null)
                      CircleAvatar(
                        radius: 28,
                        backgroundImage:
                            NetworkImage(firebaseUser!.photoURL!),
                      )
                    else
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: AppColors.primaryLight,
                        child: Text(
                          (firebaseUser?.displayName ?? 'U')[0]
                              .toUpperCase(),
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Hi, ${firebaseUser?.displayName?.split(' ').first ?? 'there'}! 👋',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const Text(
                            'Just a few details to get started',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 32),

                // College field
                AppTextField(
                  controller: _collegeCtrl,
                  label: 'College / University',
                  hint: 'e.g. GNIT, GNITC, GNU',
                  prefixIcon: Icons.school_outlined,
                  validator: (v) => v == null || v.isEmpty
                      ? 'College name is required'
                      : null,
                ),
                const SizedBox(height: 28),

                // Role selection
                Text('I am a...',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 12),
                _RoleCard(
                  title: 'Student',
                  subtitle: 'Currently enrolled in college',
                  icon: Icons.menu_book_rounded,
                  color: AppColors.studentTag,
                  selected: _selectedRole == UserRole.student,
                  onTap: () =>
                      setState(() => _selectedRole = UserRole.student),
                ),
                const SizedBox(height: 10),
                _RoleCard(
                  title: 'Alumni',
                  subtitle: 'Graduated and working professional',
                  icon: Icons.work_rounded,
                  color: AppColors.alumniTag,
                  selected: _selectedRole == UserRole.alumni,
                  onTap: () =>
                      setState(() => _selectedRole = UserRole.alumni),
                ),

                // Role-specific fields
                if (_selectedRole != null) ...[
                  const SizedBox(height: 24),
                  const Divider(),
                  const SizedBox(height: 20),
                ],

                if (_selectedRole == UserRole.student) ...[
                  AppTextField(
                    controller: _deptCtrl,
                    label: 'Department (optional)',
                    hint: 'e.g. Computer Science, ECE',
                    prefixIcon: Icons.category_outlined,
                  ),
                ],

                if (_selectedRole == UserRole.alumni) ...[
                  AppTextField(
                    controller: _gradYearCtrl,
                    label: 'Graduation year',
                    hint: 'e.g. 2020',
                    keyboardType: TextInputType.number,
                    prefixIcon: Icons.calendar_today_outlined,
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'Required';
                      if (int.tryParse(v) == null) {
                        return 'Enter a valid year';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _companyCtrl,
                    label: 'Current company',
                    hint: 'e.g. Infosys, Google',
                    prefixIcon: Icons.business_outlined,
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: _positionCtrl,
                    label: 'Current position',
                    hint: 'e.g. Software Engineer',
                    prefixIcon: Icons.badge_outlined,
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.alumniTag.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: AppColors.alumniTag.withValues(alpha: 0.3)),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.info_outline_rounded,
                            color: AppColors.alumniTag, size: 18),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Alumni accounts require admin verification before posting job leads.',
                            style: TextStyle(
                                fontSize: 13,
                                color: AppColors.alumniTag),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 32),
                AppButton(
                  label: "Let's go!",
                  isLoading: isLoading,
                  onPressed: _complete,
                  trailingIcon: Icons.arrow_forward_rounded,
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _RoleCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.06) : AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? color : AppColors.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: selected ? color : AppColors.textPrimary,
                      )),
                  Text(subtitle,
                      style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary)),
                ],
              ),
            ),
            Icon(
              selected
                  ? Icons.check_circle_rounded
                  : Icons.circle_outlined,
              color: selected ? color : AppColors.border,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}