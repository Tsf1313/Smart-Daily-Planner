import 'package:material_ui/material_ui.dart';

import '../../app/app_theme.dart';

class PlannerButton extends StatelessWidget {
  const PlannerButton({
    super.key,
    required this.onPressed,
    required this.child,
  });
  final VoidCallback? onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      color: const Color(0xffe2e8f0),
      gradient: onPressed == null
          ? null
          : const LinearGradient(
              colors: [AppColors.gradientStart, AppColors.gradientEnd],
            ),
    ),
    child: ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.transparent,
        disabledBackgroundColor: Colors.transparent,
        shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      onPressed: onPressed,
      child: child,
    ),
  );
}

class PlannerSkeleton extends StatelessWidget {
  const PlannerSkeleton({super.key});
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    label: 'Syncing tasks',
    child: ExcludeSemantics(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const SizedBox(height: 24),
          for (final width in [.75, .92, .64])
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    const CircleAvatar(
                      radius: 14,
                      backgroundColor: AppColors.primaryLight,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final size in [width, width * .6])
                            FractionallySizedBox(
                              widthFactor: size,
                              child: Container(
                                height: 10,
                                margin: const EdgeInsets.symmetric(vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xffe8ebf3),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 20),
          const LinearProgressIndicator(),
          const SizedBox(height: 12),
          const Center(child: Text('Syncing tasks…')),
        ],
      ),
    ),
  );
}

class ConnectionBanner extends StatelessWidget {
  const ConnectionBanner({
    super.key,
    required this.retry,
    this.message = 'Read-only. Reconnect to update tasks.',
  });
  final VoidCallback? retry;
  final String message;
  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xfffff1f2),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          const Icon(Icons.cloud_off_outlined, color: Color(0xffbe123c)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(fontSize: 13, color: Color(0xff9f1239)),
            ),
          ),
          OutlinedButton(
            onPressed: retry,
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xffbe123c),
              side: const BorderSide(color: AppColors.error),
            ),
            child: const Text('Retry'),
          ),
        ],
      ),
    ),
  );
}

Future<bool> confirmTaskDeletion(BuildContext context, String name) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        icon: const Center(
          child: CircleAvatar(
            backgroundColor: Color(0xffffe4e6),
            child: Icon(Icons.delete_outline, color: AppColors.error),
          ),
        ),
        title: const Text('Delete Task?', textAlign: TextAlign.center),
        content: Text(
          'Delete “$name”? This cannot be undone.',
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.spaceEvenly,
        actions: [
          FilledButton.tonal(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xffdc244b),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    ) ??
    false;

class PlannerAddIcon extends StatelessWidget {
  const PlannerAddIcon({super.key});
  @override
  Widget build(BuildContext context) => Ink(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: const LinearGradient(
        colors: [AppColors.gradientStart, AppColors.gradientEnd],
      ),
    ),
    child: const SizedBox.expand(child: Icon(Icons.add, color: Colors.white)),
  );
}

Future<bool> showTaskSuccess(
  BuildContext context,
  String title,
  String detail,
) async =>
    await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: CloseButton(onPressed: () => Navigator.pop(ctx, false)),
              ),
              const CircleAvatar(
                radius: 36,
                backgroundColor: AppColors.secondaryLight,
                child: Icon(
                  Icons.check_circle,
                  size: 42,
                  color: AppColors.success,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Task Created Successfully!',
                style: Theme.of(ctx).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppColors.primaryDark,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                    Text(
                      detail,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              PlannerButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('View in Task List'),
              ),
            ],
          ),
        ),
      ),
    ) ??
    false;
