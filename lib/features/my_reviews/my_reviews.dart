import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/enums.dart';
import 'package:tressy/core/services/review_service.dart';
import 'package:tressy/features/my_reviews/rate_visit_page.dart';
import 'package:tressy/features/profile/presentation/model/review_data.dart';
import 'package:tressy/features/widgets/add_rating_dialogue.dart';
import 'package:tressy/features/widgets/custom_button.dart';
import 'package:tressy/features/widgets/custom_dialogues.dart';
import 'package:tressy/features/widgets/custom_image.dart';
import 'package:tressy/features/widgets/custom_rating_bar.dart';
import 'package:tressy/features/profile/presentation/widgets/account_ui_components.dart';
import 'package:tressy/shared/extensions/context_extensions.dart';

class MyReviews extends StatefulWidget {
  const MyReviews({super.key});

  @override
  State<MyReviews> createState() => _MyReviewsState();
}

class _MyReviewsState extends State<MyReviews> {
  List<UserReview> _reviews = [];
  List<PendingReview> _pending = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadReviews();
  }

  Future<void> _loadReviews() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final results = await Future.wait<Object?>([
      ReviewService.fetchMyReviews(),
      ReviewService.fetchPendingReviews(),
    ]);
    if (!mounted) return;
    final result = results[0] as MyReviewsResult?;

    setState(() {
      _isLoading = false;
      _pending = results[1] as List<PendingReview>;
      if (result == null) {
        _error = 'Could not load your reviews. Please try again.';
        _reviews = [];
      } else {
        _reviews = result.reviews;
      }
    });
  }

  Future<void> _handleRate(PendingReview pending) async {
    final rating = await Navigator.of(context, rootNavigator: true).push<int?>(
      MaterialPageRoute<int?>(
        builder: (_) => RateVisitPage(
          args: RateVisitArgs.fromPendingReview(pending),
        ),
      ),
    );
    if (!mounted) return;
    if (rating != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Thanks for your review!')),
      );
    }
    await _loadReviews();
  }

  int get _headerCount =>
      (_pending.isNotEmpty ? 1 : 0) + (_reviews.isNotEmpty ? 1 : 0);

  Future<void> _handleEdit(UserReview review) async {
    final reviewData = review.toReviewData();
    final updated = await AddRatingDialogue().showAddReviewDialogue(
      context: context,
      reviewData: reviewData,
      isEditReview: true,
      onSubmit: (rating, description) {
        return ReviewService.updateReview(
          reviewId: review.id,
          rating: rating,
          description: description,
        );
      },
    );

    if (!mounted) return;

    if (updated == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Review updated')),
      );
      await _loadReviews();
    } else if (updated == false) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not update review')),
      );
    }
  }

  Future<void> _handleDelete(UserReview review) async {
    CustomDialogues.showCancelDialogue(
      context,
      title: 'delete this review',
      submitOnTap: () async {
        Navigator.of(context).pop();
        final success = await ReviewService.deleteReview(reviewId: review.id);
        if (!mounted) return;

        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Review deleted')),
          );
          await _loadReviews();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not delete review')),
          );
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = context.theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDarkMode ? AppColors.backgroundDark : AccountTokens.pageBg,
      body: Column(
        children: [
          AccountTopBar(
            title: 'My reviews',
            onBack: () => GoRouter.of(context).pop(),
          ),
          Expanded(child: SafeArea(top: false, child: _buildBody(isDarkMode))),
        ],
      ),
    );
  }

  Widget _buildBody(bool isDarkMode) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: context.textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _loadReviews,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (_reviews.isEmpty && _pending.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.rate_review_outlined,
                size: 56,
                color: Colors.grey[400],
              ),
              const SizedBox(height: 16),
              Text(
                'No reviews yet',
                style: context.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(
                'Complete a booking and share your experience',
                textAlign: TextAlign.center,
                style: context.textTheme.bodySmall?.copyWith(
                  color: Colors.grey[600],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadReviews,
      child: ListView.builder(
        padding: const EdgeInsets.only(top: 16),
        itemCount: _pending.length + _reviews.length + _headerCount,
        itemBuilder: (context, index) {
          if (_pending.isNotEmpty) {
            if (index == 0) {
              return _SectionTitle(
                'Waiting for your review (${_pending.length})',
                isDarkMode: isDarkMode,
              );
            }
            if (index <= _pending.length) {
              final pending = _pending[index - 1];
              return _PendingReviewCard(
                pending: pending,
                isDarkMode: isDarkMode,
                onRate: () => _handleRate(pending),
              );
            }
            index -= _pending.length + 1;
          }
          if (_reviews.isNotEmpty) {
            if (index == 0) {
              return _SectionTitle('Your reviews', isDarkMode: isDarkMode);
            }
            index -= 1;
          }
          final review = _reviews[index];
          return MyReviewContainer(
            reviewData: review.toReviewData(),
            onEdit: () => _handleEdit(review),
            onDelete: () => _handleDelete(review),
            isDarkMode: isDarkMode,
          );
        },
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, {required this.isDarkMode});

  final String text;
  final bool isDarkMode;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: isDarkMode ? AppColors.white : AccountTokens.darkCard,
        ),
      ),
    );
  }
}

class _PendingReviewCard extends StatelessWidget {
  const _PendingReviewCard({
    required this.pending,
    required this.isDarkMode,
    required this.onRate,
  });

  final PendingReview pending;
  final bool isDarkMode;
  final VoidCallback onRate;

  @override
  Widget build(BuildContext context) {
    final imagePath = pending.primaryImagePath;
    final services = pending.items.map((e) => e.serviceName).join(', ');
    final textColor = isDarkMode ? AppColors.white : AccountTokens.darkCard;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDarkMode ? AppColors.surfaceDark : AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDarkMode ? AppColors.borderDark : AccountTokens.cardBorder,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(10)),
            clipBehavior: Clip.antiAlias,
            child: imagePath != null
                ? CustomNetworkImage(
                    imageUrl: imagePath,
                    imageType: ImageType.images,
                  )
                : ColoredBox(
                    color: isDarkMode
                        ? AppColors.backgroundDark
                        : AppColors.borderColor,
                    child: Icon(Icons.store_outlined, color: Colors.grey[500]),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pending.storeName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.textTheme.bodyLarge?.copyWith(
                    color: textColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                if (services.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    services,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.bodySmall?.copyWith(
                      color: AccountTokens.mutedText,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            key: Key('rate_pending_${pending.appointmentId}'),
            onPressed: onRate,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryButton,
              minimumSize: const Size(72, 40),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Rate'),
          ),
        ],
      ),
    );
  }
}

class MyReviewContainer extends StatelessWidget {
  const MyReviewContainer({
    super.key,
    required this.reviewData,
    required this.onEdit,
    required this.onDelete,
    required this.isDarkMode,
  });

  final ReviewData reviewData;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final bool isDarkMode;

  String _locationLabel() {
    final city = reviewData.city?.trim();
    final district = reviewData.district?.trim();
    if (district != null && district.isNotEmpty && city != null && city.isNotEmpty) {
      return '$district, $city';
    }
    return city ?? district ?? '';
  }

  @override
  Widget build(BuildContext context) {
    final location = _locationLabel();
    final imageUrl = reviewData.storeImages?.isNotEmpty == true
        ? reviewData.storeImages!.first
        : '';

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDarkMode ? AppColors.surfaceDark : AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDarkMode ? AppColors.borderDark : AccountTokens.cardBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                ),
                clipBehavior: Clip.antiAlias,
                child: imageUrl.isNotEmpty
                    ? CustomNetworkImage(
                        imageUrl: imageUrl,
                        imageType: ImageType.images,
                      )
                    : ColoredBox(
                        color: isDarkMode
                            ? AppColors.backgroundDark
                            : AppColors.borderColor,
                        child: Icon(
                          Icons.store_outlined,
                          color: Colors.grey[500],
                        ),
                      ),
              ),
              Expanded(
                child: ListTile(
                  contentPadding: const EdgeInsets.only(left: 15),
                  title: Text(
                    reviewData.storeName ?? 'Salon',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.bodyLarge?.copyWith(
                      color: isDarkMode
                          ? AppColors.white
                          : AccountTokens.darkCard,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  subtitle: location.isEmpty
                      ? null
                      : Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            location,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.textTheme.bodyLarge?.copyWith(
                              color: isDarkMode
                                  ? AppColors.white
                                  : AccountTokens.mutedText,
                              fontWeight: FontWeight.w400,
                              fontSize: 13,
                            ),
                          ),
                        ),
                ),
              ),
              CustomPopupMenuButton(
                iconColor: isDarkMode ? AppColors.white : AppColors.black,
                items: [
                  PopupMenuItemData(
                    title: 'Edit',
                    value: '/edit',
                    onTap: onEdit,
                  ),
                  PopupMenuItemData(
                    title: 'Delete',
                    value: '/delete',
                    onTap: onDelete,
                  ),
                ],
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Divider(
              color: isDarkMode
                  ? AppColors.dividerDark
                  : AppColors.disabledColor,
              thickness: 1.5,
              height: 2,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: CustomRatingBar(
              rating: reviewData.rating?.toDouble(),
              ignoreGestures: true,
              onRatingUpdate: (_) {},
            ),
          ),
          if ((reviewData.reviewDescription ?? '').isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: isDarkMode
                    ? AppColors.backgroundDark
                    : AccountTokens.pageBg,
              ),
              child: Text(
                reviewData.reviewDescription!,
                style: context.textTheme.bodyLarge?.copyWith(
                  color: isDarkMode
                      ? AppColors.textSecondaryDark
                      : AppColors.textSecondary,
                  fontSize: 15,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
