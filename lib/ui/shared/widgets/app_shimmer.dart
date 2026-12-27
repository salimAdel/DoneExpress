import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

/// Zero-dependency animated shimmer placeholder box for skeleton loading states.
class AppShimmerBox extends StatefulWidget {
  final double width;
  final double height;
  final double borderRadius;

  const AppShimmerBox({
    super.key,
    this.width = double.infinity,
    required this.height,
    this.borderRadius = 12,
  });

  @override
  State<AppShimmerBox> createState() => _AppShimmerBoxState();
}

class _AppShimmerBoxState extends State<AppShimmerBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final base = isDark ? AppColors.darkShimmerBase : AppColors.shimmerBase;
    final highlight =
        isDark ? AppColors.darkShimmerHighlight : AppColors.shimmerHighlight;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final slide = (_controller.value * 2) - 1;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            gradient: LinearGradient(
              begin: Alignment(slide - 1, 0),
              end: Alignment(slide + 1, 0),
              colors: [base, highlight, base],
            ),
          ),
        );
      },
    );
  }
}

/// Reusable skeleton for shipment / trip list screens.
class ShipmentListSkeleton extends StatelessWidget {
  final int itemCount;
  const ShipmentListSkeleton({super.key, this.itemCount = 4});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      itemCount: itemCount,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, __) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : AppColors.lightCard,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                AppShimmerBox(width: 130, height: 16, borderRadius: 6),
                AppShimmerBox(width: 80, height: 22, borderRadius: 20),
              ],
            ),
            SizedBox(height: 12),
            AppShimmerBox(width: 200, height: 13, borderRadius: 6),
            SizedBox(height: 8),
            AppShimmerBox(width: 150, height: 12, borderRadius: 6),
          ],
        ),
      ),
    );
  }
}

/// Reusable skeleton for dashboard metric grids + cards.
class DashboardSkeleton extends StatelessWidget {
  const DashboardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      physics: const NeverScrollableScrollPhysics(),
      children: const [
        AppShimmerBox(height: 112, borderRadius: 20),
        SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: AppShimmerBox(height: 96, borderRadius: 18)),
            SizedBox(width: 12),
            Expanded(child: AppShimmerBox(height: 96, borderRadius: 18)),
          ],
        ),
        SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: AppShimmerBox(height: 96, borderRadius: 18)),
            SizedBox(width: 12),
            Expanded(child: AppShimmerBox(height: 96, borderRadius: 18)),
          ],
        ),
        SizedBox(height: 20),
        ShipmentListSkeleton(itemCount: 3),
      ],
    );
  }
}
