import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:url_launcher/url_launcher.dart';
import '../../app/theme.dart';
import '../../models/job_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../core/utils/content_filter.dart';

final jobsProvider = StreamProvider<List<JobModel>>((ref) {
  final authState = ref.watch(authProvider);
  if (authState.status != AuthStatus.authenticated) {
    return const Stream.empty();
  }
  return FirebaseFirestore.instance
      .collection('jobs')
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map((d) => JobModel.fromFirestore(d)).toList());
});

// ─── Trusted job platforms — only these domains allowed ───────────────────
const _trustedDomains = [
  'linkedin.com', 'naukri.com', 'internshala.com', 'indeed.com',
  'glassdoor.com', 'monster.com', 'shine.com', 'freshersworld.com',
  'unstop.com', 'foundit.in', 'hirist.com', 'angellist.com',
  'wellfound.com', 'jobs.lever.co', 'greenhouse.io', 'workday.com',
  'careers.google.com', 'amazon.jobs', 'microsoft.com', 'infosys.com',
  'tcs.com', 'wipro.com', 'hcl.com', 'accenture.com', 'capgemini.com',
  'cognizant.com', 'ibm.com', 'oracle.com', 'zoho.com', 'freshworks.com',
  'flipkart.com', 'swiggy.com', 'zomato.com', 'paytm.com', 'ola.com',
];

bool _isTrustedLink(String url) {
  try {
    final uri = Uri.parse(url.trim());
    if (!uri.hasScheme ||
        (!uri.scheme.startsWith('http'))) return false;
    final host = uri.host.toLowerCase().replaceFirst('www.', '');
    return _trustedDomains.any((d) => host == d || host.endsWith('.$d'));
  } catch (_) {
    return false;
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// JOBS SCREEN
// ─────────────────────────────────────────────────────────────────────────────
class JobsScreen extends ConsumerWidget {
  const JobsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final jobsAsync = ref.watch(jobsProvider);

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text('Jobs & Internships'),
        actions: [
          if (user != null)
            IconButton(
              icon: const Icon(Icons.add_circle_outline_rounded),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PostJobScreen(author: user),
                ),
              ),
            ),
        ],
      ),
      body: jobsAsync.when(
        loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.primary)),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 72, height: 72,
                  decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(20)),
                  child: const Icon(Icons.lock_outline_rounded,
                      color: AppColors.primary, size: 36),
                ),
                const SizedBox(height: 20),
                const Text('Loading...',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary)),
                const SizedBox(height: 8),
                const Text('Please wait while we connect',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 13, color: AppColors.textSecondary)),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: () => ref.refresh(jobsProvider),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (jobs) {
          if (jobs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.work_outline_rounded,
                      color: AppColors.textHint, size: 56),
                  const SizedBox(height: 16),
                  const Text('No job leads yet',
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary)),
                  const SizedBox(height: 6),
                  const Text('Alumni can post job & internship leads',
                      style: TextStyle(color: AppColors.textSecondary)),
                  if (user != null) ...[
                    const SizedBox(height: 24),
                    ElevatedButton.icon(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => PostJobScreen(author: user)),
                      ),
                      icon: const Icon(Icons.add),
                      label: const Text('Post a Lead'),
                      style: ElevatedButton.styleFrom(
                          minimumSize: const Size(160, 44)),
                    ),
                  ],
                ],
              ),
            );
          }
          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () async => ref.refresh(jobsProvider),
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: jobs.length,
              itemBuilder: (_, i) =>
                  _JobCard(job: jobs[i], currentUser: user),
            ),
          );
        },
      ),
      floatingActionButton: user != null
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => PostJobScreen(author: user)),
              ),
              backgroundColor: AppColors.primary,
              icon: const Icon(Icons.add, color: Colors.white),
              label: const Text('Post a Lead',
                  style: TextStyle(color: Colors.white)),
            )
          : null,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// JOB CARD
// ─────────────────────────────────────────────────────────────────────────────
class _JobCard extends StatelessWidget {
  final JobModel job;
  final UserModel? currentUser;
  const _JobCard({required this.job, this.currentUser});

  bool get _canDelete =>
      currentUser?.isAdmin == true || currentUser?.uid == job.authorUid;

  Future<void> _launch(String url) async {
    String finalUrl = url.trim();
    // Ensure https:// prefix for web links
    if (!finalUrl.startsWith('http://') &&
        !finalUrl.startsWith('https://') &&
        !finalUrl.startsWith('tel:') &&
        !finalUrl.startsWith('mailto:')) {
      finalUrl = 'https://$finalUrl';
    }
    final uri = Uri.parse(finalUrl);
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        // Fallback: try platform default
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
    } catch (e) {
      // Last resort fallback
      try {
        await launchUrl(uri, mode: LaunchMode.inAppWebView);
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    final isInternship = job.type == 'Internship';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 0),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(job.title,
                          style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary)),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          const Icon(Icons.business_outlined,
                              size: 13, color: AppColors.textSecondary),
                          const SizedBox(width: 4),
                          Text(job.company,
                              style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textSecondary)),
                          const SizedBox(width: 10),
                          const Icon(Icons.location_on_outlined,
                              size: 13, color: AppColors.textSecondary),
                          const SizedBox(width: 4),
                          Text(job.location,
                              style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textSecondary)),
                        ],
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isInternship
                            ? AppColors.primaryLight
                            : AppColors.success.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(job.type,
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: isInternship
                                  ? AppColors.primary
                                  : AppColors.success)),
                    ),
                    if (_canDelete)
                      GestureDetector(
                        onTap: () => _confirmDelete(context),
                        child: const Padding(
                          padding: EdgeInsets.all(8),
                          child: Icon(Icons.delete_outline,
                              color: AppColors.error, size: 18),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          // Description
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Text(job.description,
                style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                    height: 1.5),
                maxLines: 3,
                overflow: TextOverflow.ellipsis),
          ),

          // Tags
          if (job.tags.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: job.tags
                    .map((t) => Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(t,
                              style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w600)),
                        ))
                    .toList(),
              ),
            ),

          // Posted by + stipend
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 12,
                  backgroundColor:
                      AppColors.alumniTag.withValues(alpha: 0.15),
                  backgroundImage: job.authorPhoto != null
                      ? NetworkImage(job.authorPhoto!)
                      : null,
                  child: job.authorPhoto == null
                      ? Text(job.authorName[0],
                          style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppColors.alumniTag))
                      : null,
                ),
                const SizedBox(width: 6),
                Text(job.authorName,
                    style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.alumniTag,
                        fontWeight: FontWeight.w600)),
                const Spacer(),
                if (job.stipend != null)
                  Text(job.stipend!,
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.success)),
              ],
            ),
          ),

          const SizedBox(height: 12),
          const Divider(height: 1, color: AppColors.border),

          // Contact + email row
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              children: [
                TextButton.icon(
                  onPressed: () => _launch('tel:${job.contact}'),
                  icon: const Icon(Icons.call_outlined,
                      size: 16, color: AppColors.success),
                  label: Text(job.contact,
                      style: const TextStyle(
                          color: AppColors.success, fontSize: 13)),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () =>
                      _launch('mailto:${job.authorEmail}'),
                  icon: const Icon(Icons.mail_outline,
                      size: 16, color: AppColors.primary),
                  label: Text(
                    job.authorEmail.length > 18
                        ? '${job.authorEmail.substring(0, 18)}...'
                        : job.authorEmail,
                    style: const TextStyle(
                        color: AppColors.primary, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),

          // Apply Now button — opens the verified link
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _launch(job.applyLink),
                    icon: const Icon(Icons.open_in_new_rounded,
                        size: 16),
                    label: const Text('Apply Now'),
                    style: ElevatedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 42)),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  timeago.format(job.createdAt),
                  style: const TextStyle(
                      fontSize: 11, color: AppColors.textHint),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete Job Post'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await FirebaseFirestore.instance
                  .collection('jobs')
                  .doc(job.id)
                  .delete();
            },
            child: const Text('Delete',
                style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// POST JOB SCREEN
// ─────────────────────────────────────────────────────────────────────────────
class PostJobScreen extends ConsumerStatefulWidget {
  final UserModel author;
  const PostJobScreen({super.key, required this.author});

  @override
  ConsumerState<PostJobScreen> createState() => _PostJobScreenState();
}

class _PostJobScreenState extends ConsumerState<PostJobScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _companyCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _contactCtrl = TextEditingController();
  final _applyLinkCtrl = TextEditingController();
  final _stipendCtrl = TextEditingController();
  final _tagsCtrl = TextEditingController();
  String _type = 'Full Time';
  bool _posting = false;
  String? _linkError;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _companyCtrl.dispose();
    _locationCtrl.dispose();
    _descCtrl.dispose();
    _contactCtrl.dispose();
    _applyLinkCtrl.dispose();
    _stipendCtrl.dispose();
    _tagsCtrl.dispose();
    super.dispose();
  }

  String? _validateNoBadWords(String? v, String fieldName) {
    if (v == null || v.trim().isEmpty) return '$fieldName is required';
    if (ContentFilter.containsBannedWords(v)) {
      return 'Please keep language professional';
    }
    return null;
  }

  // Validate the apply link — must be from trusted domain
  String? _validateApplyLink(String? v) {
    if (v == null || v.trim().isEmpty) {
      return 'Job opening link is required';
    }
    final url = v.trim();
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      return 'Link must start with https://';
    }
    if (!_isTrustedLink(url)) {
      return 'Only trusted job platforms allowed\n(LinkedIn, Naukri, Internshala, Indeed, etc.)';
    }
    return null;
  }

  Future<void> _post() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _posting = true);

    try {
      final tags = _tagsCtrl.text
          .split(',')
          .map((t) => t.trim())
          .where((t) => t.isNotEmpty)
          .toList();

      await FirebaseFirestore.instance.collection('jobs').add({
        'authorUid': widget.author.uid,
        'authorName': widget.author.name,
        'authorPhoto': widget.author.photoUrl,
        'authorEmail': widget.author.email, // locked from profile
        'title': _titleCtrl.text.trim(),
        'company': _companyCtrl.text.trim(),
        'location': _locationCtrl.text.trim(),
        'type': _type,
        'description': _descCtrl.text.trim(),
        'contact': _contactCtrl.text.trim(),
        'applyLink': _applyLinkCtrl.text.trim(),
        'stipend': _stipendCtrl.text.trim().isNotEmpty
            ? _stipendCtrl.text.trim()
            : null,
        'tags': tags,
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Failed: $e'),
              backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text('Post a Job Lead',
            style: TextStyle(color: AppColors.textPrimary)),
        leading: const BackButton(),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton(
              onPressed: _posting ? null : _post,
              child: _posting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: AppColors.primary))
                  : const Text('Post',
                      style: TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w800,
                          fontSize: 15)),
            ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Type selector
            Row(
              children: ['Full Time', 'Internship'].map((t) {
                final selected = _type == t;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _type = t),
                    child: Container(
                      margin:
                          EdgeInsets.only(right: t == 'Full Time' ? 8 : 0),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: selected
                            ? AppColors.primary
                            : AppColors.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: selected
                              ? AppColors.primary
                              : AppColors.border,
                        ),
                      ),
                      child: Text(t,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: selected
                                  ? Colors.white
                                  : AppColors.textSecondary)),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),

            _buildField(
              controller: _titleCtrl,
              label: 'Job Title *',
              hint: 'e.g. Software Engineer Intern',
              icon: Icons.work_outline,
              validator: (v) => _validateNoBadWords(v, 'Job title'),
            ),
            _buildField(
              controller: _companyCtrl,
              label: 'Company *',
              hint: 'e.g. Infosys, Google',
              icon: Icons.business_outlined,
              validator: (v) => _validateNoBadWords(v, 'Company'),
            ),
            _buildField(
              controller: _locationCtrl,
              label: 'Location *',
              hint: 'e.g. Hyderabad / Remote',
              icon: Icons.location_on_outlined,
              validator: (v) => _validateNoBadWords(v, 'Location'),
            ),
            _buildField(
              controller: _descCtrl,
              label: 'Description *',
              hint: 'Describe the role, requirements...',
              icon: Icons.description_outlined,
              maxLines: 4,
              validator: (v) => _validateNoBadWords(v, 'Description'),
            ),
            _buildField(
              controller: _stipendCtrl,
              label: 'Stipend / Salary (optional)',
              hint: 'e.g. ₹15,000/month or ₹6 LPA',
              icon: Icons.currency_rupee_outlined,
            ),
            _buildField(
              controller: _tagsCtrl,
              label: 'Skills (optional, comma separated)',
              hint: 'e.g. Flutter, Python, SQL',
              icon: Icons.tag,
            ),

            // ── Apply Link ─────────────────────────────────────────────────
            const Divider(height: 28),
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Job Opening Link *',
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary)),
                      SizedBox(height: 2),
                      Text(
                        'Only LinkedIn, Naukri, Internshala, Indeed & other trusted platforms',
                        style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.verified_outlined,
                          size: 12, color: AppColors.success),
                      SizedBox(width: 4),
                      Text('Verified only',
                          style: TextStyle(
                              fontSize: 10,
                              color: AppColors.success,
                              fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _applyLinkCtrl,
              keyboardType: TextInputType.url,
              validator: _validateApplyLink,
              decoration: InputDecoration(
                hintText: 'https://linkedin.com/jobs/...',
                prefixIcon: const Icon(Icons.link_rounded, size: 20),
                suffixIcon: _applyLinkCtrl.text.isNotEmpty
                    ? Icon(
                        _isTrustedLink(_applyLinkCtrl.text)
                            ? Icons.check_circle_outline
                            : Icons.cancel_outlined,
                        color: _isTrustedLink(_applyLinkCtrl.text)
                            ? AppColors.success
                            : AppColors.error,
                        size: 20,
                      )
                    : null,
              ),
              onChanged: (_) => setState(() {}),
            ),

            // Trusted platforms hint
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('✅ Accepted platforms:',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary)),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      'LinkedIn', 'Naukri', 'Internshala',
                      'Indeed', 'Unstop', 'Glassdoor',
                      'Company website', 'Wellfound'
                    ]
                        .map((p) => Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(p,
                                  style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textSecondary)),
                            ))
                        .toList(),
                  ),
                ],
              ),
            ),

            // ── Contact ────────────────────────────────────────────────────
            const Divider(height: 28),
            const Text('Contact Details',
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary)),
            const SizedBox(height: 4),
            const Text(
              'Students will use these to reach out to you',
              style: TextStyle(
                  fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),

            // Mobile
            _buildField(
              controller: _contactCtrl,
              label: 'Mobile Number *',
              hint: 'e.g. 9876543210',
              icon: Icons.phone_outlined,
              keyboardType: TextInputType.phone,
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'Mobile number is required';
                }
                if (!ContentFilter.isValidMobile(v)) {
                  return 'Enter a valid 10-digit Indian mobile number';
                }
                return null;
              },
            ),

            // Email — locked from profile, read only
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Email',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary)),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.mail_outline,
                          size: 20, color: AppColors.textHint),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          widget.author.email,
                          style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.textSecondary),
                        ),
                      ),
                      const Icon(Icons.lock_outline_rounded,
                          size: 16, color: AppColors.textHint),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Auto-filled from your profile and cannot be changed',
                  style: TextStyle(
                      fontSize: 11, color: AppColors.textHint),
                ),
              ],
            ),

            const SizedBox(height: 28),
            ElevatedButton(
              onPressed: _posting ? null : _post,
              style: ElevatedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 52)),
              child: _posting
                  ? const CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2)
                  : const Text('Post Job Lead'),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary)),
          const SizedBox(height: 6),
          TextFormField(
            controller: controller,
            maxLines: maxLines,
            keyboardType: keyboardType,
            validator: validator,
            decoration: InputDecoration(
              hintText: hint,
              prefixIcon: Icon(icon, size: 20),
            ),
          ),
        ],
      ),
    );
  }
}