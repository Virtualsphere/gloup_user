import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:tressy/core/providers/location_provider.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tressy/core/constants/app_colors.dart';
import 'package:tressy/core/constants/app_sizes.dart';
import 'package:tressy/core/constants/home_design_tokens.dart';
import 'package:tressy/core/router/route_names.dart';
import 'package:tressy/core/utils/local_storage_service.dart';
import 'package:tressy/features/favorites/favorites_feature_flags.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_bloc.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_event.dart';
import 'package:tressy/features/favorites/presentation/bloc/favorites_state.dart';
import 'package:tressy/features/favorites/presentation/widgets/favorite_salon_card.dart';
import 'package:tressy/features/favorites/presentation/widgets/favorites_shimmers.dart';
import 'package:tressy/shared/extensions/context_extensions.dart';
import 'package:tressy/shared/widgets/login_required_widget.dart';

class FavoritesPage extends StatefulWidget {
  const FavoritesPage({super.key});

  @override
  State<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends State<FavoritesPage> {
  /// Salons whose heart was tapped; hidden locally until the list reloads,
  /// so the card can animate out and be restored by Undo.
  final Set<String> _removedIds = {};
  Timer? _undoSnackTimer;
  ScaffoldMessengerState? _messenger;

  @override
  void initState() {
    super.initState();
    _loadFavoritesIfAuthenticated();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _messenger = ScaffoldMessenger.maybeOf(context);
  }

  @override
  void deactivate() {
    _dismissUndoBanner();
    super.deactivate();
  }

  @override
  void dispose() {
    _undoSnackTimer?.cancel();
    super.dispose();
  }

  void _dismissUndoBanner() {
    _undoSnackTimer?.cancel();
    _undoSnackTimer = null;
    _messenger?.hideCurrentSnackBar();
  }

  /// Load request carrying the device location (distance on each card).
  LoadFavoritesEvent _loadEvent() {
    final location = context.read<LocationProvider>();
    return LoadFavoritesEvent(
      latitude: location.latitude,
      longitude: location.longitude,
    );
  }

  void _loadFavoritesIfAuthenticated() {
    final isAuthenticated = LocalStorageService.accessToken != null &&
        LocalStorageService.accessToken!.isNotEmpty;

    if (isAuthenticated) {
      context.read<FavoritesBloc>().add(_loadEvent());
    }
  }

  void _remove(String id, String name) {
    final storeId = int.tryParse(id) ?? 0;
    setState(() => _removedIds.add(id));
    context.read<FavoritesBloc>().add(ToggleFavoriteEvent(storeId, true));

    final messenger = _messenger ?? ScaffoldMessenger.of(context);
    _undoSnackTimer?.cancel();
    messenger.hideCurrentSnackBar();
    final controller = messenger.showSnackBar(SnackBar(
      content: Text('Removed $name'),
      duration: const Duration(seconds: 4),
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () {
          _undoSnackTimer?.cancel();
          _undo(id);
        },
      ),
    ));
    _undoSnackTimer = Timer(const Duration(seconds: 4), () {
      try {
        controller.close();
      } catch (_) {}
    });
  }

  void _undo(String id) {
    if (!mounted) return;
    final storeId = int.tryParse(id) ?? 0;
    setState(() => _removedIds.remove(id));
    // Toggling again re-adds the favourite.
    context.read<FavoritesBloc>().add(ToggleFavoriteEvent(storeId, false));
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = context.theme.brightness == Brightness.dark;
    return LoginRequiredWidget(
      title: 'Login to View Favorites',
      message: 'Please login to save and view your favorite salons.',
      showBrowseAsGuest: false,
      onLoginSuccess: () {
        context.read<FavoritesBloc>().add(_loadEvent());
      },
      child: BlocListener<FavoritesBloc, FavoritesState>(
        listenWhen: (previous, current) {
          return current.status == FavoritesStatus.success &&
              previous.status != current.status;
        },
        listener: (context, state) {
          // Reload favorites after a successful toggle (no toast)
          context.read<FavoritesBloc>().add(_loadEvent());
        },
        child: BlocListener<FavoritesBloc, FavoritesState>(
          listenWhen: (a, b) => a.favoritesList != b.favoritesList,
          listener: (context, state) {
            // A reload dropped the removed salons; forget them so a later
            // re-favourite is not hidden.
            final ids = state.favoritesList.map((s) => s.id).toSet();
            _removedIds.retainWhere(ids.contains);
          },
          child: Scaffold(
            backgroundColor: isDarkMode
                ? AppColors.backgroundDark
                : HomeDesignTokens.pageBackground,
            body: SafeArea(
              child: BlocBuilder<FavoritesBloc, FavoritesState>(
                builder: (context, state) {
                  final visible = state.favoritesList
                      .where((s) => !_removedIds.contains(s.id))
                      .toList();
                  return RefreshIndicator(
                    onRefresh: () async {
                      context
                          .read<FavoritesBloc>()
                          .add(_loadEvent());
                      await Future.delayed(const Duration(milliseconds: 500));
                    },
                    child: CustomScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        SliverToBoxAdapter(
                          child: _Header(
                            savedCount: visible.length,
                            showCount:
                                state.listStatus == FavoritesListStatus.loaded,
                          ),
                        ),
                        if (state.listStatus == FavoritesListStatus.loading &&
                            state.favoritesList.isEmpty)
                          SliverToBoxAdapter(
                            child: FavoritesShimmers.favoritesSalonListShimmer(
                                context),
                          ),
                        if (state.listStatus == FavoritesListStatus.failure)
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: _Message(
                              key: const Key('favorites_error'),
                              icon: Icons.error_outline,
                              title: state.listErrorMessage ??
                                  'Failed to load favorites',
                              actionLabel: 'Retry',
                              onAction: () => context
                                  .read<FavoritesBloc>()
                                  .add(_loadEvent()),
                            ),
                          ),
                        if (state.listStatus == FavoritesListStatus.loaded &&
                            visible.isEmpty)
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: _Message(
                              key: const Key('favorites_empty'),
                              icon: Icons.favorite_border,
                              title: 'No favorites yet',
                              subtitle:
                                  'Tap the heart on a salon to save it here',
                              actionLabel: 'Explore salons',
                              onAction: () => context.go(RouteNames.home),
                            ),
                          ),
                        if (state.favoritesList.isNotEmpty &&
                            state.listStatus != FavoritesListStatus.failure)
                          SliverPadding(
                            padding: EdgeInsets.fromLTRB(
                              HomeDesignTokens.screenGutter,
                              14,
                              HomeDesignTokens.screenGutter,
                              0,
                            ),
                            sliver: SliverList(
                              delegate: SliverChildBuilderDelegate(
                                (context, index) {
                                  final salon = state.favoritesList[index];
                                  return FavoriteSalonCard(
                                    key: ValueKey('fav_${salon.id}'),
                                    salon: salon,
                                    removed: _removedIds.contains(salon.id),
                                    onRemove: () =>
                                        _remove(salon.id, salon.salonName),
                                    onTap: () => GoRouter.of(context).push(
                                      RouteNames.salonDetails,
                                      extra: {
                                        'salonId': salon.id,
                                        'salonName': salon.salonName,
                                      },
                                    ),
                                  );
                                },
                                childCount: state.favoritesList.length,
                              ),
                            ),
                          ),
                        SliverToBoxAdapter(
                            child: SizedBox(height: AppSizes.spaceXXL)),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final int savedCount;
  final bool showCount;

  const _Header({required this.savedCount, required this.showCount});

  /// "8 saved"
  static String savedLabel(int n) => '$n saved';

  @override
  Widget build(BuildContext context) {
    final isDarkMode = context.theme.brightness == Brightness.dark;
    final surfaceColor =
        isDarkMode ? AppColors.backgroundDark : HomeDesignTokens.surface;
    final borderColor = isDarkMode
        ? Colors.white.withValues(alpha: 0.12)
        : HomeDesignTokens.border;
    final titleColor =
        isDarkMode ? Colors.white : HomeDesignTokens.textPrimary;

    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        border: Border(bottom: BorderSide(color: borderColor, width: 1)),
      ),
      padding: EdgeInsets.fromLTRB(
        HomeDesignTokens.screenGutter,
        16,
        HomeDesignTokens.screenGutter,
        14,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                'Favorites',
                style: GoogleFonts.inter(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: titleColor,
                ),
              ),
              if (showCount)
                Text(
                  savedLabel(savedCount),
                  key: const Key('favorites_saved'),
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: HomeDesignTokens.textSecondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _SegmentPill(
                label: 'Salons · $savedCount',
                selected: true,
              ),
              if (FavoritesFeatureFlags.servicesTab) ...[
                const SizedBox(width: 8),
                const _SegmentPill(
                  label: 'Services · 0',
                  selected: false,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _SegmentPill extends StatelessWidget {
  final String label;
  final bool selected;

  const _SegmentPill({required this.label, required this.selected});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: selected
            ? HomeDesignTokens.accentBlueBg
            : HomeDesignTokens.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: selected
              ? HomeDesignTokens.textPrimary
              : HomeDesignTokens.border,
          width: 1,
        ),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          fontSize: 13,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          color: selected
              ? HomeDesignTokens.textPrimary
              : HomeDesignTokens.textSecondary,
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final String actionLabel;
  final VoidCallback onAction;

  const _Message({
    super.key,
    required this.icon,
    required this.title,
    required this.actionLabel,
    required this.onAction,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(AppSizes.paddingL),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 64,
                color: context.colorScheme.onSurface.withValues(alpha: 0.3)),
            SizedBox(height: AppSizes.spaceM),
            Text(title,
                textAlign: TextAlign.center,
                style: context.textTheme.titleMedium),
            if (subtitle != null) ...[
              SizedBox(height: AppSizes.spaceS),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: context.textTheme.bodyMedium?.copyWith(
                  color: context.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ],
            SizedBox(height: AppSizes.spaceL),
            ElevatedButton(onPressed: onAction, child: Text(actionLabel)),
          ],
        ),
      ),
    );
  }
}
