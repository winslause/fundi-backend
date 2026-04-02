import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'models.dart';
import 'data.dart';
import 'components.dart';
import 'api_service.dart';

// Base Modal Wrapper
class BaseModal extends StatelessWidget {
  final String title;
 final Widget child;
  final double? height;

  const BaseModal({
    super.key,
    required this.title,
    required this.child,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 800;
    
    return Container(
      height: height ?? (isMobile ? MediaQuery.of(context).size.height * 0.9 : 600),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 20,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: Column(
        children: [
          // Handle bar
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          
          // Header
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2C2C2C),
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                  splashRadius: 20,
                ),
              ],
            ),
          ),
          
          const Divider(height: 1),
          
          // Content
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

// ==================== JOB DETAILS MODAL ====================

class JobDetailsModal extends StatefulWidget {
  final Job job;
  final VoidCallback? onApplicationSubmitted;

  const JobDetailsModal({super.key, required this.job, this.onApplicationSubmitted});

  @override
  State<JobDetailsModal> createState() => _JobDetailsModalState();
}

class _JobDetailsModalState extends State<JobDetailsModal> {
  bool _isApplying = false;
  
  @override
  Widget build(BuildContext context) {
    final category = MockData.categories.firstWhere(
      (c) => c.id == widget.job.categoryId,
      orElse: () => MockData.categories.first,
    );
    // Use client info from job if available (from API), otherwise fallback to MockData
    final clientName = widget.job.clientName ?? MockData.getClientById(widget.job.clientId)?.name ?? 'Unknown';
    final clientImage = widget.job.clientImage ?? MockData.getClientById(widget.job.clientId)?.profileImage;
    final clientRating = widget.job.clientRating ?? MockData.getClientById(widget.job.clientId)?.rating ?? 0;
    final clientReviewCount = widget.job.clientReviewCount ?? MockData.getClientById(widget.job.clientId)?.reviewCount ?? 0;
    final applications = MockData.getApplicationsForJob(widget.job.id);

    return BaseModal(
      title: 'Job Details',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Category and status
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: category.color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(category.icon, style: const TextStyle(fontSize: 14)),
                    const SizedBox(width: 6),
                    Text(
                      category.name,
                      style: TextStyle(
                        fontSize: 12,
                        color: category.color,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: _getStatusColor(widget.job.status).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _getStatusText(widget.job.status),
                  style: TextStyle(
                    fontSize: 12,
                    color: _getStatusColor(widget.job.status),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          
          const SizedBox(height: 20),
          
          // Title
          Text(
            widget.job.title,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2C2C2C),
            ),
          ),
          
          const SizedBox(height: 12),
          
          // Client info
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundImage: clientImage != null
                      ? CachedNetworkImageProvider(clientImage)
                      : null,
                  child: clientImage == null
                      ? Text(clientName.isNotEmpty ? clientName[0] : '?')
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        clientName,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF2C2C2C),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.star,
                            color: const Color(0xFFB87333),
                            size: 14,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '$clientRating ($clientReviewCount reviews)',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 20),
          
          // Budget and location
          Row(
            children: [
              Expanded(
                child: _buildInfoCard(
                  icon: Icons.attach_money,
                  label: 'Budget',
                  value: MockData.formatCurrency(widget.job.budget),
                  color: const Color(0xFFB87333),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildInfoCard(
                  icon: Icons.location_on,
                  label: 'Location',
                  value: widget.job.location,
                  color: Colors.blue,
                ),
              ),
            ],
          ),
          
          const SizedBox(height: 12),
          
          Row(
            children: [
              Expanded(
                child: _buildInfoCard(
                  icon: Icons.access_time,
                  label: 'Posted',
                  value: MockData.formatDate(widget.job.postedAt),
                  color: Colors.green,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildInfoCard(
                  icon: Icons.people,
                  label: 'Applications',
                  value: '${widget.job.applicationsCount}',
                  color: Colors.purple,
                ),
              ),
            ],
          ),
          
          const SizedBox(height: 20),
          
          // Description
          const Text(
            'Description',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2C2C2C),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            widget.job.description,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade700,
              height: 1.5,
            ),
          ),
          
          const SizedBox(height: 20),
          
          // Required skills
          const Text(
            'Required Skills',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2C2C2C),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: widget.job.requiredSkills.map((skill) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  skill,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade700,
                  ),
                ),
              );
            }).toList(),
          ),
          
          const SizedBox(height: 20),
          
          // Applications list (if any)
          if (applications.isNotEmpty) ...[
            const Text(
              'Current Applications',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2C2C2C),
              ),
            ),
            const SizedBox(height: 12),
            ...applications.map((app) => _buildApplicationTile(app)).toList(),
          ],
          
          const SizedBox(height: 24),
          
          // Action buttons
          if (widget.job.status == JobStatus.open) ...[
            Row(
              children: [
                Expanded(
                  child: OutlineButton(
                    text: 'Message Client',
                    onPressed: () {
                      Navigator.pop(context);
                      context.showMessageModal(
                        widget.job.clientId,
                        jobId: widget.job.id,
                        recipientName: clientName,
                        recipientImage: clientImage,
                      );
                    },
                    icon: Icons.message,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: PrimaryButton(
                    text: _isApplying ? 'Applying...' : 'Apply Now',
                    onPressed: _isApplying
                        ? null
                        : () {
                            setState(() => _isApplying = true);
                            Future.delayed(const Duration(seconds: 1), () {
                              if (!mounted) return;
                              Navigator.pop(context);
                              _showApplicationModal(widget.job);
                            });
                          },
                    isLoading: _isApplying,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInfoCard({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.grey.shade500,
                  ),
                ),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: color,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildApplicationTile(JobApplication application) {
    final fundi = MockData.getFundiById(application.fundiId);
    
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundImage: fundi?.profileImage != null
                ? CachedNetworkImageProvider(fundi!.profileImage!)
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fundi?.name ?? 'Unknown',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2C2C2C),
                  ),
                ),
                Text(
                  'Bid: ${MockData.formatCurrency(application.proposedBid)}',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: _getApplicationStatusColor(application.status).withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              _getApplicationStatusText(application.status),
              style: TextStyle(
                fontSize: 10,
                color: _getApplicationStatusColor(application.status),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showApplicationModal(Job job) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ApplicationModal(
        job: job,
        onApplicationSubmitted: widget.onApplicationSubmitted,
      ),
    );
  }

  Color _getStatusColor(JobStatus status) {
    switch (status) {
      case JobStatus.open:
        return Colors.green;
      case JobStatus.inProgress:
        return Colors.blue;
      case JobStatus.completed:
        return Colors.purple;
      case JobStatus.cancelled:
        return Colors.red;
    }
  }

  String _getStatusText(JobStatus status) {
    switch (status) {
      case JobStatus.open:
        return 'Open';
      case JobStatus.inProgress:
        return 'In Progress';
      case JobStatus.completed:
        return 'Completed';
      case JobStatus.cancelled:
        return 'Cancelled';
    }
  }

  Color _getApplicationStatusColor(ApplicationStatus status) {
    switch (status) {
      case ApplicationStatus.pending:
        return Colors.orange;
      case ApplicationStatus.accepted:
        return Colors.green;
      case ApplicationStatus.rejected:
        return Colors.red;
      case ApplicationStatus.withdrawn:
        return Colors.grey;
    }
  }

  String _getApplicationStatusText(ApplicationStatus status) {
    switch (status) {
      case ApplicationStatus.pending:
        return 'Pending';
      case ApplicationStatus.accepted:
        return 'Accepted';
      case ApplicationStatus.rejected:
        return 'Rejected';
      case ApplicationStatus.withdrawn:
        return 'Withdrawn';
    }
  }
}

// ==================== FUNDI PROFILE MODAL ====================

class FundiProfileModal extends StatelessWidget {
  final Fundi fundi;

  const FundiProfileModal({super.key, required this.fundi});

  @override
  Widget build(BuildContext context) {
    final reviews = MockData.getReviewsForFundi(fundi.id);

    return BaseModal(
      title: 'Fundi Profile',
      height: 700,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with image
          Row(
            children: [
              CircleAvatar(
                radius: 40,
                backgroundImage: fundi.profileImage != null
                    ? CachedNetworkImageProvider(fundi.profileImage!)
                    : null,
                child: fundi.profileImage == null
                    ? Text(
                        fundi.name[0],
                        style: const TextStyle(fontSize: 30),
                      )
                    : null,
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            fundi.name,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF2C2C2C),
                            ),
                          ),
                        ),
                        if (fundi.isVerified)
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.green,
                            ),
                            child: const Icon(Icons.check, size: 12, color: Colors.white),
                          ),
                        if (fundi.isFeatured) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFB87333),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text(
                              'FEATURED',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      fundi.title,
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.star, color: Color(0xFFB87333), size: 16),
                        const SizedBox(width: 4),
                        Text(
                          '${fundi.rating} (${fundi.reviewCount} reviews)',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          
          const SizedBox(height: 24),
          
          // Stats
          Row(
            children: [
              Expanded(
                child: _buildStatItem(
                  icon: Icons.work,
                  label: 'Jobs Done',
                  value: '${fundi.jobsCompleted}',
                ),
              ),
              Expanded(
                child: _buildStatItem(
                  icon: Icons.access_time,
                  label: 'Member Since',
                  value: '${DateTime.now().year - fundi.joinedAt.year} yrs',
                ),
              ),
              Expanded(
                child: _buildStatItem(
                  icon: Icons.attach_money,
                  label: 'Hourly Rate',
                  value: MockData.formatCurrency(fundi.hourlyRate),
                ),
              ),
            ],
          ),
          
          const SizedBox(height: 24),
          
          // Bio
          const Text(
            'About',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2C2C2C),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            fundi.bio,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade700,
              height: 1.5,
            ),
          ),
          
          const SizedBox(height: 20),
          
          // Skills
          const Text(
            'Skills',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2C2C2C),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: fundi.skills.map((skill) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFB87333).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  skill,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFFB87333),
                  ),
                ),
              );
            }).toList(),
          ),
          
          const SizedBox(height: 20),
          
          // Languages
          const Text(
            'Languages',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2C2C2C),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: fundi.languages.map((lang) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  lang,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade700,
                  ),
                ),
              );
            }).toList(),
          ),
          
          const SizedBox(height: 20),
          
          // Reviews
          if (reviews.isNotEmpty) ...[
            const Text(
              'Recent Reviews',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2C2C2C),
              ),
            ),
            const SizedBox(height: 12),
            ...reviews.take(3).map((review) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ReviewCard(review: review),
            )),
          ],
          
          const SizedBox(height: 24),
          
          // Action buttons
          Row(
            children: [
              Expanded(
                child: OutlineButton(
                  text: 'View Portfolio',
                  onPressed: () {
                    // TODO: Show portfolio modal
                  },
                  icon: Icons.work,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PrimaryButton(
                  text: 'Hire Now',
                  onPressed: () {
                    Navigator.pop(context);
                    // TODO: Show hire/application modal
                  },
                  icon: Icons.handshake,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Icon(icon, color: const Color(0xFFB87333), size: 20),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2C2C2C),
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              color: Colors.grey.shade500,
            ),
          ),
        ],
      ),
    );
  }
}

// ==================== APPLICATION MODAL ====================

class ApplicationModal extends StatefulWidget {
  final Job job;
  final VoidCallback? onApplicationSubmitted;

  const ApplicationModal({super.key, required this.job, this.onApplicationSubmitted});

  @override
  State<ApplicationModal> createState() => _ApplicationModalState();
}

class _ApplicationModalState extends State<ApplicationModal> {
  final _formKey = GlobalKey<FormState>();
  final _bidController = TextEditingController();
  final _coverLetterController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _bidController.dispose();
    _coverLetterController.dispose();
    super.dispose();
  }

  void _handleSubmit() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isSubmitting = true);
      
      try {
        // Debug: Log the values being sent
        debugPrint('ApplicationModal: Submitting application...');
        debugPrint('ApplicationModal: Job ID: ${widget.job.id}');
        debugPrint('ApplicationModal: Bid: ${_bidController.text}');
        debugPrint('ApplicationModal: Cover Letter: ${_coverLetterController.text}');
        
        // Call the actual API to submit the application
        final response = await ApiService.applyForJob(
          jobId: widget.job.id,
          proposedBid: double.parse(_bidController.text),
          coverLetter: _coverLetterController.text,
        );
        
        if (!mounted) return;
        
        if (response.success) {
          Navigator.pop(context); // Close application modal
          
          // Call the callback to refresh dashboard data
          widget.onApplicationSubmitted?.call();
          
          // Show success message
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: const Icon(
                Icons.check_circle,
                color: Color(0xFFB87333),
                size: 60,
              ),
              content: const Text(
                'Application submitted successfully!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  color: Color(0xFF2C2C2C),
                ),
              ),
              actions: [
                Center(
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      backgroundColor: const Color(0xFFB87333),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 12),
                    ),
                    child: const Text('OK'),
                  ),
                ),
              ],
            ),
          );
        } else {
          // Show error message
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to submit application: ${response.message}'),
              backgroundColor: Colors.red,
            ),
          );
          setState(() => _isSubmitting = false);
        }
      } catch (e) {
        if (!mounted) return;
        
        // Show error message
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return BaseModal(
      title: 'Apply for Job',
      child: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Job info
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.job.title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2C2C2C),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.job.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(Icons.attach_money, size: 14, color: Colors.grey.shade500),
                      const SizedBox(width: 4),
                      Text(
                        'Budget: ${MockData.formatCurrency(widget.job.budget)}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade700,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            
            const SizedBox(height: 20),
            
            // Bid amount
            TextFormField(
              controller: _bidController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Your Bid (KSh)',
                hintText: 'Enter your proposed amount',
                prefixIcon: const Icon(Icons.attach_money, color: Color(0xFFB87333)),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter your bid amount';
                }
                final bid = double.tryParse(value);
                if (bid == null) {
                  return 'Please enter a valid number';
                }
                if (bid < 0) {
                  return 'Bid amount cannot be negative';
                }
                if (bid > widget.job.budget * 1.5) {
                  return 'Bid is too high (max ${MockData.formatCurrency(widget.job.budget * 1.5)})';
                }
                return null;
              },
            ),
            
            const SizedBox(height: 16),
            
            // Cover letter
            TextFormField(
              controller: _coverLetterController,
              maxLines: 5,
              decoration: InputDecoration(
                labelText: 'Cover Letter',
                hintText: 'Explain why you\'re the best candidate for this job...',
                alignLabelWithHint: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please write a cover letter';
                }
                if (value.length < 20) {
                  return 'Cover letter must be at least 20 characters';
                }
                return null;
              },
            ),
            
            const SizedBox(height: 24),
            
            // Submit button
            PrimaryButton(
              text: 'SUBMIT APPLICATION',
              onPressed: _isSubmitting ? null : _handleSubmit,
              isLoading: _isSubmitting,
              width: double.infinity,
            ),
          ],
        ),
      ),
    );
  }
}

// ==================== REVIEW MODAL ====================

class ReviewModal extends StatefulWidget {
  final String jobId;
  final String fundiId;

  const ReviewModal({
    super.key,
    required this.jobId,
    required this.fundiId,
  });

  @override
  State<ReviewModal> createState() => _ReviewModalState();
}

class _ReviewModalState extends State<ReviewModal> {
  double _rating = 0;
  final _commentController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BaseModal(
      title: 'Write a Review',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Rate your experience',
            style: TextStyle(
              fontSize: 14,
              color: Color(0xFF2C2C2C),
            ),
          ),
          const SizedBox(height: 12),
          
          // Rating stars
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(5, (index) {
              return GestureDetector(
                onTap: () {
                  setState(() {
                    _rating = index + 1;
                  });
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Icon(
                    index < _rating ? Icons.star : Icons.star_border,
                    color: const Color(0xFFB87333),
                    size: 40,
                  ),
                ),
              );
            }),
          ),
          
          const SizedBox(height: 20),
          
          // Comment
          TextFormField(
            controller: _commentController,
            maxLines: 4,
            decoration: InputDecoration(
              labelText: 'Your Review',
              hintText: 'Share your experience working with this fundi...',
              alignLabelWithHint: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
          
          const SizedBox(height: 24),
          
          // Submit button
          PrimaryButton(
            text: 'SUBMIT REVIEW',
            onPressed: _rating == 0 || _isSubmitting
                ? null
                : () {
                    setState(() => _isSubmitting = true);
                    Future.delayed(const Duration(seconds: 1), () {
                      if (!mounted) return;
                      Navigator.pop(context);
                      // Show success message
                    });
                  },
            isLoading: _isSubmitting,
            width: double.infinity,
          ),
        ],
      ),
    );
  }
}

// ==================== CONFIRMATION MODAL ====================

class ConfirmationModal extends StatelessWidget {
  final String title;
  final String message;
  final String confirmText;
  final String cancelText;
  final VoidCallback onConfirm;
  final bool isDestructive;

  const ConfirmationModal({
    super.key,
    required this.title,
    required this.message,
    required this.confirmText,
    required this.cancelText,
    required this.onConfirm,
    this.isDestructive = false,
  });

  @override
  Widget build(BuildContext context) {
    return BaseModal(
      title: title,
      child: Column(
        children: [
          const SizedBox(height: 20),
          
          // Icon
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: (isDestructive ? Colors.red : const Color(0xFFB87333))
                  .withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isDestructive ? Icons.warning : Icons.help,
              color: isDestructive ? Colors.red : const Color(0xFFB87333),
              size: 40,
            ),
          ),
          
          const SizedBox(height: 20),
          
          // Message
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 15,
              color: Color(0xFF2C2C2C),
              height: 1.5,
            ),
          ),
          
          const SizedBox(height: 30),
          
          // Buttons
          Row(
            children: [
              Expanded(
                child: OutlineButton(
                  text: cancelText,
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: PrimaryButton(
                  text: confirmText,
                  onPressed: () {
                    Navigator.pop(context);
                    onConfirm();
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ==================== MESSAGE MODAL ====================

class MessageModal extends StatefulWidget {
  final String recipientId;
  final String? jobId;
  final bool isAssignedJob; // Whether this is a job assigned to the current fundi
  String? recipientName; // Optional: recipient name from API
  String? recipientImage; // Optional: recipient image from API

  MessageModal({
    super.key,
    required this.recipientId,
    this.jobId,
    this.isAssignedJob = false,
    this.recipientName,
    this.recipientImage,
  });

  @override
  State<MessageModal> createState() => _MessageModalState();
}

class _MessageModalState extends State<MessageModal> {
  final _messageController = TextEditingController();
  final _quotationAmountController = TextEditingController();
  final _quotationDescriptionController = TextEditingController();
  bool _isSending = false;
  bool _hasText = false;
  bool _showChart = false;
  bool _showQuotation = false;
  bool _isLoadingChart = true;
  bool _isSubmittingQuotation = false;
  List<Map<String, dynamic>> _messageStats = [];
  int _totalSent = 0;
  int _totalReceived = 0;
  // Local state for recipient info
  String? _recipientName;
  String? _recipientImage;

  @override
  void initState() {
    super.initState();
    _messageController.addListener(_onTextChanged);
    // Initialize local state from widget parameters
    _recipientName = widget.recipientName;
    _recipientImage = widget.recipientImage;
    _loadMessageStats();
  }

  Future<void> _loadMessageStats() async {
    setState(() {
      _isLoadingChart = true;
    });
    
    try {
      // Get messages with this recipient to build stats
      final response = await ApiService.getMessages(widget.recipientId);
      
      if (response.success && response.data != null) {
        final messages = response.data['messages'] as List<dynamic>?;
        
        // Get other user info from API response
        final otherUser = ApiService.getOtherUserFromMessages(response.data);
        if (otherUser != null && mounted) {
          setState(() {
            // Update recipient info from API
            _recipientName = otherUser.name;
            _recipientImage = otherUser.profileImage;
          });
        }
        if (messages != null && messages.isNotEmpty) {
          // Build last 7 days stats from actual messages
          final now = DateTime.now();
          final Map<String, Map<String, int>> dailyStats = {};
          
          // Initialize last 7 days
          for (int i = 6; i >= 0; i--) {
            final day = now.subtract(Duration(days: i));
            final dayKey = _getDayKey(day);
            dailyStats[dayKey] = {'sent': 0, 'received': 0};
          }
          
          int totalSent = 0;
          int totalReceived = 0;
          
          final currentUserId = ApiService.currentUser?.id ?? '';
          
          for (final msg in messages) {
            final senderId = msg['sender_id']?.toString() ?? '';
            final createdAt = msg['created_at']?.toString();
            
            if (createdAt != null) {
              final msgDate = DateTime.tryParse(createdAt);
              if (msgDate != null) {
                final dayKey = _getDayKey(msgDate);
                if (dailyStats.containsKey(dayKey)) {
                  if (senderId == currentUserId) {
                    dailyStats[dayKey]!['sent'] = (dailyStats[dayKey]!['sent'] ?? 0) + 1;
                    totalSent++;
                  } else if (senderId == widget.recipientId) {
                    dailyStats[dayKey]!['received'] = (dailyStats[dayKey]!['received'] ?? 0) + 1;
                    totalReceived++;
                  }
                }
              }
            }
          }
          
          setState(() {
            _messageStats = dailyStats.entries.map((e) {
              return {
                'day': e.key,
                'sent': e.value['sent'] ?? 0,
                'received': e.value['received'] ?? 0,
              };
            }).toList();
            _totalSent = totalSent;
            _totalReceived = totalReceived;
            _isLoadingChart = false;
          });
        } else {
          setState(() {
            _messageStats = _getDefaultStats();
            _isLoadingChart = false;
          });
        }
      } else {
        setState(() {
          _messageStats = _getDefaultStats();
          _isLoadingChart = false;
        });
      }
    } catch (e) {
      setState(() {
        _messageStats = _getDefaultStats();
        _isLoadingChart = false;
      });
    }
  }
  
  String _getDayKey(DateTime date) {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return days[date.weekday - 1];
  }
  
  List<Map<String, dynamic>> _getDefaultStats() {
    return [
      {'day': 'Mon', 'sent': 0, 'received': 0},
      {'day': 'Tue', 'sent': 0, 'received': 0},
      {'day': 'Wed', 'sent': 0, 'received': 0},
      {'day': 'Thu', 'sent': 0, 'received': 0},
      {'day': 'Fri', 'sent': 0, 'received': 0},
      {'day': 'Sat', 'sent': 0, 'received': 0},
      {'day': 'Sun', 'sent': 0, 'received': 0},
    ];
  }

  void _onTextChanged() {
    final hasText = _messageController.text.isNotEmpty;
    if (hasText != _hasText) {
      setState(() {
        _hasText = hasText;
      });
    }
  }

  void _toggleQuotation() {
    setState(() {
      _showQuotation = !_showQuotation;
    });
  }

  Future<void> _submitQuotation() async {
    // Check if user is logged in
    if (!ApiService.isLoggedIn) {
      Navigator.pop(context); // Close message modal
      Navigator.pushNamed(context, '/login');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please login to send a quotation'),
          backgroundColor: Color(0xFFB87333),
        ),
      );
      return;
    }
    
    if (_quotationAmountController.text.isEmpty || _quotationDescriptionController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please fill in all quotation fields'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final amount = double.tryParse(_quotationAmountController.text);
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid amount'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isSubmittingQuotation = true;
    });

    final response = await ApiService.submitQuotation(
      jobId: widget.jobId!,
      amount: amount,
      description: _quotationDescriptionController.text,
    );

    if (mounted) {
      setState(() {
        _isSubmittingQuotation = false;
      });

      if (response.success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Quotation submitted successfully'),
            backgroundColor: Color(0xFFB87333),
          ),
        );
        _quotationAmountController.clear();
        _quotationDescriptionController.clear();
        setState(() {
          _showQuotation = false;
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to submit quotation: ${response.message}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _messageController.removeListener(_onTextChanged);
    _messageController.dispose();
    _quotationAmountController.dispose();
    _quotationDescriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Use passed recipient info if available, otherwise fall back to MockData
    final recipient = MockData.getUserById(widget.recipientId);
    final isMobile = MediaQuery.of(context).size.width < 800;

    return Container(
      height: isMobile ? MediaQuery.of(context).size.height * 0.85 : 650,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 20,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: Column(
        children: [
          // Handle bar
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          
          // Header
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Text(
                  'Send Message',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2C2C2C),
                  ),
                ),
                const Spacer(),
                // Toggle chart button
                TextButton.icon(
                  onPressed: () {
                    setState(() {
                      _showChart = !_showChart;
                    });
                  },
                  icon: Icon(_showChart ? Icons.chat : Icons.bar_chart, size: 18),
                  label: Text(_showChart ? 'Chat' : 'Stats'),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFFB87333),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                  splashRadius: 20,
                ),
              ],
            ),
          ),
          
          const Divider(height: 1),
          
          // Content
          Expanded(
            child: _showChart ? _buildChartView() : _buildMessageView(recipient),
          ),
        ],
      ),
    );
  }
  
  Widget _buildMessageView(dynamic recipient) {
    // Use local state (updated from API) if available, otherwise fall back to widget params or MockData
    final displayName = _recipientName ?? widget.recipientName ?? recipient?.name ?? 'Unknown';
    final displayImage = _recipientImage ?? widget.recipientImage ?? recipient?.profileImage;
    final displayRole = recipient?.role ?? UserRole.client;
    final displayId = widget.recipientId;
    
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Recipient info
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundImage: displayImage != null
                      ? CachedNetworkImageProvider(displayImage)
                      : null,
                  child: displayImage == null
                      ? Text(
                          displayName.isNotEmpty ? displayName[0].toUpperCase() : 'U',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFB87333),
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF2C2C2C),
                        ),
                      ),
                      if (widget.jobId != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Regarding: Job #${widget.jobId}',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 20),
          
          // Message input
          TextFormField(
            controller: _messageController,
            maxLines: 5,
            decoration: InputDecoration(
              labelText: 'Message',
              hintText: 'Type your message here...',
              alignLabelWithHint: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
          
          const SizedBox(height: 20),
          
          // Send button
          PrimaryButton(
            text: 'SEND MESSAGE',
            onPressed: _isSending || !_hasText
                ? null
                : () async {
                    // Check if user is logged in
                    if (!ApiService.isLoggedIn) {
                      Navigator.pop(context); // Close message modal
                      Navigator.pushNamed(context, '/login');
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Please login to send a message'),
                          backgroundColor: Color(0xFFB87333),
                        ),
                      );
                      return;
                    }
                    
                    setState(() => _isSending = true);
                    
                    // Call API to send message
                    final response = await ApiService.sendMessage(
                      receiverId: widget.recipientId,
                      content: _messageController.text,
                      jobId: widget.jobId,
                    );
                    
                    if (mounted) {
                      setState(() => _isSending = false);
                      
                      if (response.success) {
                        // Refresh chart data
                        _loadMessageStats();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Message sent successfully'),
                            backgroundColor: Color(0xFFB87333),
                          ),
                        );
                        _messageController.clear();
                        // Switch to chart view to show updated stats
                        setState(() {
                          _showChart = true;
                        });
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Failed to send: ${response.message}'),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    }
                  },
            isLoading: _isSending,
            width: double.infinity,
          ),
          
          // Quotation option for assigned jobs
          if (widget.isAssignedJob && widget.jobId != null) ...[
            const SizedBox(height: 16),
            if (!_showQuotation)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _toggleQuotation,
                  icon: const Icon(Icons.request_quote),
                  label: const Text('SEND QUOTATION'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFB87333),
                    side: const BorderSide(color: Color(0xFFB87333)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              )
            else ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFB87333).withOpacity(0.05),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFB87333).withOpacity(0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.request_quote, color: Color(0xFFB87333)),
                        const SizedBox(width: 8),
                        const Text(
                          'Send Quotation',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFB87333),
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          icon: const Icon(Icons.close, size: 20),
                          onPressed: _toggleQuotation,
                          color: Colors.grey,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _quotationAmountController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Amount (KSh)',
                        hintText: 'Enter quotation amount',
                        prefixIcon: const Icon(Icons.attach_money, color: Color(0xFFB87333)),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _quotationDescriptionController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: 'Description',
                        hintText: 'Describe the work to be done...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _isSubmittingQuotation ? null : _submitQuotation,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFB87333),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: _isSubmittingQuotation
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('SUBMIT QUOTATION'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
  
  Widget _buildChartView() {
    if (_isLoadingChart) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFFB87333)),
      );
    }
    
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Communication Chart
          const Text(
            'Communication Overview (Last 7 Days)',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2C2C2C),
            ),
          ),
          const SizedBox(height: 16),
          
          // Simple bar chart
          Container(
            height: 150,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: _messageStats.map((stat) {
                final maxVal = _getMaxValue();
                final sentHeight = maxVal > 0 ? (stat['sent'] as int).toDouble() / maxVal * 100 : 0.0;
                final receivedHeight = maxVal > 0 ? (stat['received'] as int).toDouble() / maxVal * 100 : 0.0;
                
                return Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Received bar
                        Container(
                          width: 12,
                          height: receivedHeight,
                          decoration: BoxDecoration(
                            color: Colors.blue.shade400,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 4),
                        // Sent bar
                        Container(
                          width: 12,
                          height: sentHeight,
                          decoration: BoxDecoration(
                            color: const Color(0xFFB87333),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      stat['day'] as String,
                      style: TextStyle(
                        fontSize: 10,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),
          
          const SizedBox(height: 12),
          
          // Legend
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildLegendItem('Sent', const Color(0xFFB87333)),
              const SizedBox(width: 20),
              _buildLegendItem('Received', Colors.blue.shade400),
            ],
          ),
          
          const SizedBox(height: 20),
          
          // Message stats
          Row(
            children: [
              Expanded(
                child: _buildStatCard(
                  icon: Icons.send,
                  label: 'Total Sent',
                  value: '$_totalSent',
                  color: const Color(0xFFB87333),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildStatCard(
                  icon: Icons.inbox,
                  label: 'Total Received',
                  value: '$_totalReceived',
                  color: Colors.blue,
                ),
              ),
            ],
          ),
          
          const SizedBox(height: 20),
          
          // Back to chat button
          SizedBox(
            width: double.infinity,
            child: OutlineButton(
              text: 'Back to Chat',
              onPressed: () {
                setState(() {
                  _showChart = false;
                });
              },
            ),
          ),
        ],
      ),
    );
  }
  
  double _getMaxValue() {
    int maxVal = 0;
    for (final stat in _messageStats) {
      final sent = stat['sent'] as int;
      final received = stat['received'] as int;
      if (sent > maxVal) maxVal = sent;
      if (received > maxVal) maxVal = received;
    }
    return maxVal > 0 ? maxVal.toDouble() : 5.0; // Minimum of 5 for visibility
  }
  
  Widget _buildLegendItem(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Colors.grey.shade600,
          ),
        ),
      ],
    );
  }
  
  Widget _buildStatCard({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// Extension for easy modal access
extension ModalExtensions on BuildContext {
  void showJobDetails(Job job, {VoidCallback? onApplicationSubmitted}) {
    showModalBottomSheet(
      context: this,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => JobDetailsModal(
        job: job,
        onApplicationSubmitted: onApplicationSubmitted,
      ),
    );
  }

  void showFundiProfile(Fundi fundi) {
    showModalBottomSheet(
      context: this,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => FundiProfileModal(fundi: fundi),
    );
  }

  void showApplicationModal(Job job, {VoidCallback? onApplicationSubmitted}) {
    showModalBottomSheet(
      context: this,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ApplicationModal(
        job: job,
        onApplicationSubmitted: onApplicationSubmitted,
      ),
    );
  }

  void showReviewModal(String jobId, String fundiId) {
    showModalBottomSheet(
      context: this,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ReviewModal(jobId: jobId, fundiId: fundiId),
    );
  }

  void showConfirmationModal({
    required String title,
    required String message,
    required String confirmText,
    required String cancelText,
    required VoidCallback onConfirm,
    bool isDestructive = false,
  }) {
    showModalBottomSheet(
      context: this,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ConfirmationModal(
        title: title,
        message: message,
        confirmText: confirmText,
        cancelText: cancelText,
        onConfirm: onConfirm,
        isDestructive: isDestructive,
      ),
    );
  }

  void showMessageModal(String recipientId, {String? jobId, bool isAssignedJob = false, String? recipientName, String? recipientImage}) {
    showModalBottomSheet(
      context: this,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => MessageModal(
        recipientId: recipientId,
        jobId: jobId,
        isAssignedJob: isAssignedJob,
        recipientName: recipientName,
        recipientImage: recipientImage,
      ),
    );
  }
}

// ==================== ADMIN MESSAGE MODAL WITH CHART ====================

class AdminMessageModal extends StatefulWidget {
  final User user;

  const AdminMessageModal({super.key, required this.user});

  @override
  State<AdminMessageModal> createState() => _AdminMessageModalState();
}

class _AdminMessageModalState extends State<AdminMessageModal> {
  final _messageController = TextEditingController();
  bool _isSending = false;
  bool _hasText = false;

  // Mock chart data - in real app, fetch from API
  final List<Map<String, dynamic>> _messageStats = [
    {'day': 'Mon', 'sent': 5, 'received': 3},
    {'day': 'Tue', 'sent': 8, 'received': 6},
    {'day': 'Wed', 'sent': 3, 'received': 7},
    {'day': 'Thu', 'sent': 12, 'received': 9},
    {'day': 'Fri', 'sent': 7, 'received': 4},
    {'day': 'Sat', 'sent': 2, 'received': 1},
    {'day': 'Sun', 'sent': 4, 'received': 2},
  ];

  @override
  void initState() {
    super.initState();
    _messageController.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    final hasText = _messageController.text.isNotEmpty;
    if (hasText != _hasText) {
      setState(() {
        _hasText = hasText;
      });
    }
  }

  @override
  void dispose() {
    _messageController.removeListener(_onTextChanged);
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 800;

    return Container(
      height: isMobile ? MediaQuery.of(context).size.height * 0.7 : 550,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 20,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: Column(
        children: [
          // Handle bar
          Container(
            margin: const EdgeInsets.only(top: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          
          // Header
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundImage: widget.user.profileImage != null
                      ? CachedNetworkImageProvider(widget.user.profileImage!)
                      : null,
                  backgroundColor: const Color(0xFFB87333).withOpacity(0.1),
                  child: widget.user.profileImage == null
                      ? Text(
                          widget.user.name.isNotEmpty ? widget.user.name[0].toUpperCase() : '?',
                          style: const TextStyle(
                            color: Color(0xFFB87333),
                            fontWeight: FontWeight.bold,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Message ${widget.user.name}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF2C2C2C),
                        ),
                      ),
                      Row(
                        children: [
                          RoleBadge(role: widget.user.role),
                          if (widget.user.phone.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Icon(Icons.phone, size: 12, color: Colors.grey.shade500),
                            const SizedBox(width: 2),
                            Text(
                              widget.user.phone,
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade500,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                  splashRadius: 20,
                ),
              ],
            ),
          ),
          
          const Divider(height: 1),
          
          // Content
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Communication Chart
                  const Text(
                    'Communication Overview (Last 7 Days)',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2C2C2C),
                    ),
                  ),
                  const SizedBox(height: 16),
                  
                  // Simple bar chart
                  Container(
                    height: 150,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: _messageStats.map((stat) {
                        final maxVal = 15.0;
                        final sentHeight = (stat['sent'] as int).toDouble() / maxVal * 100;
                        final receivedHeight = (stat['received'] as int).toDouble() / maxVal * 100;
                        
                        return Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // Received bar
                                Container(
                                  width: 12,
                                  height: receivedHeight,
                                  decoration: BoxDecoration(
                                    color: Colors.blue.shade400,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                // Sent bar
                                Container(
                                  width: 12,
                                  height: sentHeight,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFB87333),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              stat['day'] as String,
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                  
                  const SizedBox(height: 12),
                  
                  // Legend
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildLegendItem('Sent', const Color(0xFFB87333)),
                      const SizedBox(width: 20),
                      _buildLegendItem('Received', Colors.blue.shade400),
                    ],
                  ),
                  
                  const SizedBox(height: 20),
                  
                  // Message stats
                  Row(
                    children: [
                      Expanded(
                        child: _buildStatCard(
                          icon: Icons.send,
                          label: 'Total Sent',
                          value: '41',
                          color: const Color(0xFFB87333),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildStatCard(
                          icon: Icons.inbox,
                          label: 'Total Received',
                          value: '32',
                          color: Colors.blue,
                        ),
                      ),
                    ],
                  ),
                  
                  const SizedBox(height: 20),
                  
                  // Send message section
                  const Text(
                    'Send Message',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2C2C2C),
                    ),
                  ),
                  const SizedBox(height: 12),
                  
                  TextFormField(
                    controller: _messageController,
                    maxLines: 3,
                    decoration: InputDecoration(
                      hintText: 'Type your message here...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      contentPadding: const EdgeInsets.all(12),
                    ),
                  ),
                  
                  const SizedBox(height: 16),
                  
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _isSending || !_hasText
                          ? null
                          : () async {
                              // Check if user is logged in
                              if (!ApiService.isLoggedIn) {
                                Navigator.pop(context); // Close message modal
                                Navigator.pushNamed(context, '/login');
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Please login to send a message'),
                                    backgroundColor: Color(0xFFB87333),
                                  ),
                                );
                                return;
                              }
                              
                              setState(() => _isSending = true);
                              
                              // Call API to send message
                              final response = await ApiService.sendMessage(
                                receiverId: widget.user.id,
                                content: _messageController.text,
                              );
                              
                              if (mounted) {
                                setState(() => _isSending = false);
                                
                                if (response.success) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Message sent successfully'),
                                      backgroundColor: Color(0xFFB87333),
                                    ),
                                  );
                                  _messageController.clear();
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Failed to send: ${response.message}'),
                                      backgroundColor: Colors.red,
                                    ),
                                  );
                                }
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFB87333),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: _isSending
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('SEND MESSAGE'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Colors.grey.shade600,
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}