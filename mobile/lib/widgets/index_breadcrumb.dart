import 'package:flutter/material.dart';

/// Breadcrumb horizontal: raiz + segmentos do caminho atual.
class IndexBreadcrumb extends StatelessWidget {
  const IndexBreadcrumb({
    super.key,
    required this.rootLabel,
    required this.segments,
    required this.onTapRoot,
    required this.onTapSegment,
  });

  final String rootLabel;
  final List<String> segments;
  final VoidCallback onTapRoot;

  /// Índice do segmento tocado (0-based). O último fica desabilitado.
  final ValueChanged<int> onTapSegment;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          TextButton(
            onPressed: onTapRoot,
            child: Text(rootLabel, overflow: TextOverflow.ellipsis),
          ),
          for (var i = 0; i < segments.length; i++) ...[
            const Icon(Icons.chevron_right, size: 18),
            TextButton(
              onPressed: i == segments.length - 1 ? null : () => onTapSegment(i),
              child: Text(segments[i]),
            ),
          ],
        ],
      ),
    );
  }
}
