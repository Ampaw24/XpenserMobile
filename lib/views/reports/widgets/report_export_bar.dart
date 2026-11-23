import 'package:expenser/core/utils/responsive/responsive.dart';
import 'package:expenser/core/utils/theme/app_palette.dart';
import 'package:expenser/viewmodels/report_viewmodel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Pinned bottom actions: email the PDF, share it, or preview/print it.
class ReportExportBar extends ConsumerWidget {
  const ReportExportBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final running = ref.watch(reportExportProvider);
    final gutter = context.contentGutter;
    final buttonHeight = context.rs(52);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(top: BorderSide(color: palette.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            gutter,
            context.rs(12),
            gutter,
            context.rs(12),
          ),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: buttonHeight,
                  child: ElevatedButton.icon(
                    onPressed:
                        running == null
                            ? () => _run(context, ref, ReportExportAction.email)
                            : null,
                    icon: _ActionIcon(
                      icon: Icons.mail_outline_rounded,
                      busy: running == ReportExportAction.email,
                    ),
                    label: const Text('Email report'),
                  ),
                ),
              ),
              SizedBox(width: context.rs(10)),
              _SquareAction(
                tooltip: 'Share PDF',
                icon: Icons.ios_share_rounded,
                size: buttonHeight,
                busy: running == ReportExportAction.share,
                onPressed:
                    running == null
                        ? () => _run(context, ref, ReportExportAction.share)
                        : null,
              ),
              SizedBox(width: context.rs(10)),
              _SquareAction(
                tooltip: 'Preview or print',
                icon: Icons.print_outlined,
                size: buttonHeight,
                busy: running == ReportExportAction.preview,
                onPressed:
                    running == null
                        ? () => _run(context, ref, ReportExportAction.preview)
                        : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _run(
    BuildContext context,
    WidgetRef ref,
    ReportExportAction action,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await ref.read(reportExportProvider.notifier).run(action);
    final message = switch (result) {
      ReportExportResult.done => null,
      ReportExportResult.sharedInstead =>
        'No email app found, so the share sheet was opened instead.',
      ReportExportResult.failed =>
        'Could not create the report. Please try again.',
    };
    if (message == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class _SquareAction extends StatelessWidget {
  const _SquareAction({
    required this.tooltip,
    required this.icon,
    required this.size,
    required this.busy,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final double size;
  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SizedBox.square(
      dimension: size,
      child: IconButton.filledTonal(
        tooltip: tooltip,
        onPressed: onPressed,
        style: IconButton.styleFrom(
          backgroundColor: palette.surfaceMuted,
          foregroundColor: palette.textPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(context.rs(16)),
          ),
        ),
        icon: _ActionIcon(icon: icon, busy: busy),
      ),
    );
  }
}

class _ActionIcon extends StatelessWidget {
  const _ActionIcon({required this.icon, required this.busy});

  final IconData icon;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final size = context.rs(20);
    if (!busy) return Icon(icon, size: size);
    return SizedBox.square(
      dimension: size,
      child: const CircularProgressIndicator(strokeWidth: 2),
    );
  }
}
