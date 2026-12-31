import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../config/app_theme.dart';
import '../core/errors/api_exception.dart';

/// Building blocks shared by every screen: page frame, sheets, dialogs, messages and
/// the empty / error / loading states.

/// Keeps the app readable on every screen: text follows the phone's text size up to a limit the
/// layouts can hold, and wide screens (tablets, foldables, landscape) get a centred column.
class AppFrame extends StatelessWidget {
  static const double maxWidth = 760;
  static const double maxTextScale = 1.3;

  final Widget child;
  const AppFrame({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final side = math.max(0.0, (mq.size.width - maxWidth) / 2);

    EdgeInsets trim(EdgeInsets e) => e.copyWith(
      left: math.max(0, e.left - side),
      right: math.max(0, e.right - side),
    );

    final data = mq.copyWith(
      size: Size(mq.size.width - side * 2, mq.size.height),
      padding: trim(mq.padding),
      viewPadding: trim(mq.viewPadding),
      textScaler: mq.textScaler.clamp(maxScaleFactor: maxTextScale),
    );
    // The tree keeps the same shape at every width, so rotating the phone never resets a screen.
    return ColoredBox(
      color: side > 0 ? AppTheme.borderLight : AppTheme.baseCanvas,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: side),
        child: MediaQuery(data: data, child: child),
      ),
    );
  }
}

/// The message to show for a failed call.
String errorText(
  Object error, [
  String fallback = 'Something went wrong. Please try again.',
]) => switch (error) {
  ApiException() => error.message,
  InputProblem() => error.message,
  _ => fallback,
};

void showSnack(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? AppTheme.errorRed : null,
      ),
    );
}

/// Runs [action] and reports the outcome. Returns true when it worked.
Future<bool> runWithSnack(
  BuildContext context,
  Future<void> Function() action, {
  String? success,
}) async {
  try {
    await action();
    if (success != null && context.mounted) showSnack(context, success);
    return true;
  } catch (e) {
    if (context.mounted) showSnack(context, errorText(e), error: true);
    return false;
  }
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirm,
  String cancel = 'Cancel',
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppTheme.slateMuted),
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirm),
          ),
        ],
      ),
    ) ??
    false;

/// Asks for a short text such as a reason. Returns null when cancelled.
Future<String?> askText(
  BuildContext context, {
  required String title,
  String? message,
  required String label,
  String? hint,
  required String submit,
  int min = 0,
  int max = 500,
  String initial = '',
}) => showDialog<String>(
  context: context,
  builder: (_) => _AskTextDialog(
    title: title,
    message: message,
    label: label,
    hint: hint,
    submit: submit,
    min: min,
    max: max,
    initial: initial,
  ),
);

class _AskTextDialog extends StatefulWidget {
  final String title, label, submit, initial;
  final String? message, hint;
  final int min, max;
  const _AskTextDialog({
    required this.title,
    this.message,
    required this.label,
    this.hint,
    required this.submit,
    required this.min,
    required this.max,
    required this.initial,
  });

  @override
  State<_AskTextDialog> createState() => _AskTextDialogState();
}

class _AskTextDialogState extends State<_AskTextDialog> {
  late final _ctrl = TextEditingController(text: widget.initial);
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _ctrl.text.trim();
    if (text.length < widget.min) {
      setState(() => _error = 'Write at least ${widget.min} characters.');
      return;
    }
    Navigator.pop(context, text);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.message != null) ...[
            Text(widget.message!),
            const SizedBox(height: 16),
          ],
          TextField(
            controller: _ctrl,
            minLines: widget.max > 100 ? 3 : 1,
            maxLines: widget.max > 100 ? 5 : 1,
            maxLength: widget.max,
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            decoration: InputDecoration(
              labelText: widget.label,
              hintText: widget.hint,
              errorText: _error,
              alignLabelWithHint: true,
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        style: TextButton.styleFrom(foregroundColor: AppTheme.slateMuted),
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(onPressed: _submit, child: Text(widget.submit)),
    ],
  );
}

/// A bottom sheet with a title that scrolls when long and stays above the keyboard.
Future<T?> showAppSheet<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (ctx) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
    child: SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(title, style: Theme.of(ctx).textTheme.titleLarge),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: builder(ctx),
            ),
          ),
        ],
      ),
    ),
  ),
);

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 32, color: AppTheme.coolGrey),
        const SizedBox(height: 12),
        Text(
          title,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        if (message != null) ...[
          const SizedBox(height: 4),
          Text(
            message!,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        if (actionLabel != null && onAction != null) ...[
          const SizedBox(height: 16),
          OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ],
    ),
  );
}

class ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const ErrorState({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: Icons.cloud_off_outlined,
    title: 'Could not load this',
    message: message,
    actionLabel: 'Try again',
    onAction: onRetry,
  );
}

/// Smooth pulsing shimmer effect for skeleton loading placeholders.
class SkeletonShimmer extends StatefulWidget {
  final Widget child;
  const SkeletonShimmer({super.key, required this.child});

  @override
  State<SkeletonShimmer> createState() => _SkeletonShimmerState();
}

class _SkeletonShimmerState extends State<SkeletonShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1150),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = AppTheme.borderLight;
    final highlight = AppTheme.surfaceElevated;
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (_, child) {
        final t = _controller.value;
        final slide = -1.0 + 3.0 * t;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment(slide - 1.0, 0),
            end: Alignment(slide + 1.0, 0),
            colors: [base, highlight.withValues(alpha: 0.72), base],
            stops: const [0.2, 0.5, 0.8],
          ).createShader(bounds),
          child: child,
        );
      },
    );
  }
}

/// A single shimmer placeholder bar or box.
class SkeletonBox extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;
  const SkeletonBox({super.key, this.width, this.height = 12, this.radius = 6});

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: AppTheme.borderLight,
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}

/// Animated shimmer placeholder cards shown while backend data loads.
class SkeletonList extends StatelessWidget {
  final int count;
  final double height;
  final EdgeInsetsGeometry padding;
  const SkeletonList({
    super.key,
    this.count = 4,
    this.height = 96,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading',
    child: ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      padding: padding,
      itemCount: count,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, __) => Container(
        height: height,
        padding: EdgeInsets.all(height >= 72 ? 16 : 12),
        decoration: AppTheme.cardDecoration,
        child: SkeletonShimmer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _bar(0.55, 14),
              const SizedBox(height: 10),
              _bar(0.9, 10),
              if (height >= 90) ...[const SizedBox(height: 8), _bar(0.7, 10)],
              if (height >= 140) ...[
                const SizedBox(height: 12),
                _bar(0.42, 10),
              ],
            ],
          ),
        ),
      ),
    ),
  );

  Widget _bar(double width, double height) => FractionallySizedBox(
    widthFactor: width,
    child: SkeletonBox(height: height, radius: 4),
  );
}

/// Heading of a page section, with an optional link on the right.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            if (actionLabel != null)
              TextButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(subtitle!, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ],
    ),
  );
}

/// Grid for small cards. Row height is [fixed] plus [text] scaled with the text size, so large text
/// is never cut off. [roomy] cards hold a line of text beside an icon and go one per row when two
/// would not fit.
SliverGridDelegate cardGrid(
  BuildContext context, {
  required double fixed,
  required double text,
  bool roomy = false,
}) {
  final width = MediaQuery.sizeOf(context).width;
  final scaler = MediaQuery.textScalerOf(context);
  return SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: width >= 600
        ? 4
        : roomy && scaler.scale(1) * 290 > width
        ? 1
        : 2,
    mainAxisSpacing: 10,
    crossAxisSpacing: 10,
    mainAxisExtent: fixed + scaler.scale(text),
  );
}
