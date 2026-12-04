import 'dart:async';
import 'dart:math';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:material_ui/material_ui.dart';
import '../../models/card_block_content.dart';
import '../../models/matching_block_content.dart';

class MatchingBlockWidget extends StatefulWidget {
  final MatchingBlockContent content;

  const MatchingBlockWidget({super.key, required this.content});

  @override
  State<MatchingBlockWidget> createState() => _MatchingBlockWidgetState();
}

class _MatchingBlockWidgetState extends State<MatchingBlockWidget> {
  late List<MatchingPair> _leftItems;
  late List<MatchingPair> _rightItems;
  final Set<String> _matchedIds = {};
  String? _selectedLeftId;
  String? _errorLeftId;
  String? _errorRightId;
  Timer? _errorTimer;

  @override
  void initState() {
    super.initState();
    _setupShuffledLists();
  }

  @override
  void didUpdateWidget(covariant MatchingBlockWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.content.pairs.length != widget.content.pairs.length ||
        oldWidget.content.instruction != widget.content.instruction) {
      _resetGame();
    }
  }

  @override
  void dispose() {
    _errorTimer?.cancel();
    super.dispose();
  }

  void _setupShuffledLists() {
    final pairs = widget.content.pairs;
    _leftItems = List<MatchingPair>.from(pairs);
    _rightItems = List<MatchingPair>.from(pairs);

    if (pairs.length > 1) {
      final seed = pairs.fold<int>(0, (acc, p) => acc ^ p.id.hashCode);
      _leftItems.shuffle(Random(seed));
      _rightItems.shuffle(Random(seed + 31));
    }
  }

  void _resetGame() {
    _errorTimer?.cancel();
    setState(() {
      _matchedIds.clear();
      _selectedLeftId = null;
      _errorLeftId = null;
      _errorRightId = null;
      _setupShuffledLists();
    });
  }

  void _onLeftTap(MatchingPair pair) {
    if (_matchedIds.contains(pair.id)) return;
    setState(() {
      _errorLeftId = null;
      _errorRightId = null;
      _selectedLeftId = _selectedLeftId == pair.id ? null : pair.id;
    });
  }

  void _onRightTap(MatchingPair rightPair) {
    if (_matchedIds.contains(rightPair.id) || _selectedLeftId == null) return;

    final leftId = _selectedLeftId!;
    if (leftId == rightPair.id) {
      setState(() {
        _matchedIds.add(leftId);
        _selectedLeftId = null;
        _errorLeftId = null;
        _errorRightId = null;
      });
    } else {
      _errorTimer?.cancel();
      setState(() {
        _errorLeftId = leftId;
        _errorRightId = rightPair.id;
        _selectedLeftId = null;
      });
      _errorTimer = Timer(const Duration(milliseconds: 650), () {
        if (!mounted) return;
        setState(() {
          _errorLeftId = null;
          _errorRightId = null;
        });
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final allMatched =
        widget.content.pairs.isNotEmpty &&
        _matchedIds.length == widget.content.pairs.length;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.content.instruction,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  children: _leftItems.map((pair) {
                    final isMatched = _matchedIds.contains(pair.id);
                    final isSelected = _selectedLeftId == pair.id;
                    final isError = _errorLeftId == pair.id;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _MatchingTile(
                        isMatched: isMatched,
                        isSelected: isSelected,
                        isError: isError,
                        onTap: () => _onLeftTap(pair),
                        child: _LeftResourceView(resource: pair.left),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  children: _rightItems.map((pair) {
                    final isMatched = _matchedIds.contains(pair.id);
                    final isError = _errorRightId == pair.id;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _MatchingTile(
                        isMatched: isMatched,
                        isSelected: false,
                        isError: isError,
                        onTap: () => _onRightTap(pair),
                        child: Text(
                          pair.right,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
          if (allMatched) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.green.shade400),
              ),
              child: Row(
                children: [
                  Icon(Icons.celebration_outlined, color: Colors.green.shade800),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '¡Todos los pares conectados!',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.green.shade900,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _resetGame,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Reiniciar'),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MatchingTile extends StatelessWidget {
  final bool isMatched;
  final bool isSelected;
  final bool isError;
  final VoidCallback onTap;
  final Widget child;

  const _MatchingTile({
    required this.isMatched,
    required this.isSelected,
    required this.isError,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    Color borderColor = colorScheme.outlineVariant;
    Color fillColor = colorScheme.surface;

    if (isMatched) {
      borderColor = Colors.green.shade600;
      fillColor = Colors.green.withValues(alpha: 0.14);
    } else if (isError) {
      borderColor = colorScheme.error;
      fillColor = colorScheme.errorContainer.withValues(alpha: 0.45);
    } else if (isSelected) {
      borderColor = colorScheme.primary;
      fillColor = colorScheme.primaryContainer.withValues(alpha: 0.35);
    }

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: isMatched ? null : onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: fillColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: borderColor,
            width: (isMatched || isSelected || isError) ? 1.8 : 1,
          ),
        ),
        child: Center(child: child),
      ),
    );
  }
}

class _LeftResourceView extends StatelessWidget {
  final CardResource resource;

  const _LeftResourceView({required this.resource});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    switch (resource.kind) {
      case CardResourceKind.latex:
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Math.tex(
            resource.value,
            mathStyle: MathStyle.text,
            textStyle: theme.textTheme.titleMedium,
            onErrorFallback: (_) => Text(
              resource.value,
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        );
      case CardResourceKind.code:
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Text(
            resource.value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontFamily: 'monospace',
              fontWeight: FontWeight.w600,
            ),
          ),
        );
      case CardResourceKind.image:
        return SizedBox(
          height: 44,
          child: Image.network(
            resource.value,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
          ),
        );
      case CardResourceKind.text:
        return Text(
          resource.value,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        );
    }
  }
}
