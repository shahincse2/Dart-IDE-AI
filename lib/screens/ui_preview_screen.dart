import 'package:flutter/material.dart';

import '../services/ui_runner_service.dart';
import '../utils/constants.dart';

/// How a preview turns a script into a widget. The screen uses the real
/// interpreter unless a test gives it another one.
typedef PreviewBuilder = Widget Function(String source, BuildContext context);

/// Section 37's "UI Run": renders the given Dart source as a real,
/// live Flutter widget tree, full-screen.
///
/// This is a snapshot, not a live-reload preview — it interprets
/// [source] as it was at the moment "Preview UI" was tapped. Editing
/// the file afterwards doesn't update an already-open preview; go back
/// and tap "Preview UI" again. Wiring live-reload-on-edit is possible
/// but adds real complexity (re-interpreting on every keystroke would
/// need debouncing, and any state the interpreted widget holds would
/// need a policy for whether it resets on each reload) — left for a
/// later phase if it turns out to matter in practice.
///
/// Widgets with their own state (`StatefulWidget`, `StatefulBuilder`,
/// `setState`) work inside a preview.
class UiPreviewScreen extends StatefulWidget {
  final String source;

  /// Replaces the interpreter (tests only).
  final PreviewBuilder? buildPreview;

  const UiPreviewScreen({super.key, required this.source, this.buildPreview});

  @override
  State<UiPreviewScreen> createState() => _UiPreviewScreenState();
}

class _UiPreviewScreenState extends State<UiPreviewScreen> {
  late final UiRunnerService _service = UiRunnerService();
  int _reloadToken = 0;

  // The interpreter works on the UI thread: while it builds (the first time it
  // can take seconds) nothing on the screen moves or reacts. So the screen
  // first says "Preparing", lets that be drawn, and only then builds.
  bool _preparing = true;

  @override
  void initState() {
    super.initState();
    _buildAfterNextFrame();
  }

  void _buildAfterNextFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 60));
      if (!mounted) return;
      if (widget.buildPreview == null) _service.warmup();
      setState(() {
        _reloadToken++;
        _preparing = false;
      });
    });
  }

  void _reload() {
    setState(() => _preparing = true);
    _buildAfterNextFrame();
  }

  Widget _content() {
    // Keying on _reloadToken forces a genuinely fresh interpretation
    // (and fresh widget state) when the user taps Reload, rather
    // than Flutter reusing the previous build's element tree.
    try {
      final build = widget.buildPreview ?? _service.buildWidget;
      return KeyedSubtree(
        key: ValueKey(_reloadToken),
        child: build(widget.source, context),
      );
    } catch (error) {
      return _UiPreviewError(error: error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('UI Preview'),
        leading: IconButton(
          tooltip: 'Close preview',
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            tooltip: 'Reload',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _preparing ? null : _reload,
          ),
        ],
      ),
      body: _preparing ? const _Preparing() : _content(),
    );
  }
}

class _Preparing extends StatelessWidget {
  const _Preparing();

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: AppConstants.spaceMd),
          Text('Preparing preview…', style: style.titleMedium),
          const SizedBox(height: AppConstants.spaceSm),
          Text(
            'The first preview takes a little longer.',
            style: style.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _UiPreviewError extends StatelessWidget {
  final Object error;

  const _UiPreviewError({required this.error});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final message = error.toString();
    // "Type 'Widget' not found" (and similar "Type 'X' not found"
    // messages for other Material classes) is confirmed, on a real
    // device, to almost always mean the script is missing its
    // `import 'package:flutter/material.dart';` line — interpreted UI
    // scripts are ordinary Dart source, imports included, not
    // implicitly Flutter-aware.
    final looksLikeMissingImport = message.contains("not found");

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppConstants.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.error_outline_rounded, color: scheme.error),
              const SizedBox(width: AppConstants.spaceSm),
              Expanded(
                child: Text(
                  "Couldn't render this as a UI script",
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppConstants.spaceSm),
          const Text(
            'UI Preview expects a top-level '
            'Widget build(BuildContext context) function, built from '
            'real Flutter Material widgets.',
          ),
          if (looksLikeMissingImport) ...[
            const SizedBox(height: AppConstants.spaceSm),
            Text(
              "This often means the script is missing "
              "import 'package:flutter/material.dart'; at the top — "
              "add it and try again.",
              style:
                  TextStyle(fontWeight: FontWeight.w600, color: scheme.primary),
            ),
          ],
          const SizedBox(height: AppConstants.spaceMd),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppConstants.spaceMd),
            decoration: BoxDecoration(
              color: scheme.errorContainer,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              message,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 12.5,
                color: scheme.onErrorContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
