import 'dart:async';
import 'dart:math';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/locale_controller.dart';
import '../../models/card_block_content.dart';
import '../../models/matching_block_content.dart';

class MatchingBlockWidget extends StatefulWidget {
  final MatchingBlockContent content;
  final bool examMode;
  final bool examSubmitted;
  final Map<String, String>? matchedPairs;
  final bool? isSubmitted;
  final bool? isLocked;
  final ValueChanged<Map<String, String>>? onPairsChanged;
  final ValueChanged<bool?>? onAnswerEvaluated;

  const MatchingBlockWidget({
    super.key,
    required this.content,
    this.examMode = false,
    this.examSubmitted = false,
    this.matchedPairs,
    this.isSubmitted,
    this.isLocked,
    this.onPairsChanged,
    this.onAnswerEvaluated,
  });

  @override
  State<MatchingBlockWidget> createState() => _MatchingBlockWidgetState();
}

class _MatchingBlockWidgetState extends State<MatchingBlockWidget>
    with AutomaticKeepAliveClientMixin {
  late List<MatchingPair> _leftItems;
  late List<MatchingPair> _rightItems;
  final Set<String> _matchedIds = {};
  final Map<String, String> _examPairs = {};
  String? _selectedLeftId;
  String? _errorLeftId;
  String? _errorRightId;
  Timer? _errorTimer;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _setupShuffledLists();
    _syncFromParent();
  }

  @override
  void didUpdateWidget(covariant MatchingBlockWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.content.pairs.length != widget.content.pairs.length ||
        oldWidget.content.instruction != widget.content.instruction) {
      _resetGame();
    } else {
      _syncFromParent();
    }
  }

  void _syncFromParent() {
    final parentPairs = widget.matchedPairs;
    if (parentPairs == null) return;
    if (widget.examMode) {
      _examPairs
        ..clear()
        ..addAll(parentPairs);
    } else {
      _matchedIds
        ..clear()
        ..addAll(parentPairs.keys);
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
      _examPairs.clear();
      _selectedLeftId = null;
      _errorLeftId = null;
      _errorRightId = null;
      _setupShuffledLists();
    });
    widget.onPairsChanged?.call(const <String, String>{});
    widget.onAnswerEvaluated?.call(null);
  }

  void _notifyExamProgress() {
    if (!widget.examMode) return;
    widget.onPairsChanged?.call(Map<String, String>.from(_examPairs));
    if (_examPairs.length < widget.content.pairs.length) {
      widget.onAnswerEvaluated?.call(null);
    } else {
      final allCorrect = _examPairs.entries.every((e) => e.key == e.value);
      widget.onAnswerEvaluated?.call(allCorrect);
    }
  }

  void _onLeftTap(MatchingPair pair) {
    final submitted = widget.isSubmitted ?? widget.examSubmitted;
    final locked = widget.isLocked ?? (widget.examMode && submitted);
    if (locked) return;

    if (widget.examMode) {
      setState(() {
        if (_examPairs.containsKey(pair.id) && _selectedLeftId == null) {
          _examPairs.remove(pair.id);
        } else {
          _selectedLeftId = _selectedLeftId == pair.id ? null : pair.id;
        }
      });
      _notifyExamProgress();
      return;
    }

    if (_matchedIds.contains(pair.id)) return;
    setState(() {
      _errorLeftId = null;
      _errorRightId = null;
      _selectedLeftId = _selectedLeftId == pair.id ? null : pair.id;
    });
  }

  void _onRightTap(MatchingPair rightPair) {
    final submitted = widget.isSubmitted ?? widget.examSubmitted;
    final locked = widget.isLocked ?? (widget.examMode && submitted);
    if (locked) return;

    if (widget.examMode) {
      if (_selectedLeftId == null) {
        setState(() {
          _examPairs.removeWhere((_, rId) => rId == rightPair.id);
        });
        _notifyExamProgress();
        return;
      }

      final leftId = _selectedLeftId!;
      setState(() {
        _examPairs.removeWhere((_, rId) => rId == rightPair.id);
        _examPairs[leftId] = rightPair.id;
        _selectedLeftId = null;
      });
      _notifyExamProgress();
      return;
    }

    if (_matchedIds.contains(rightPair.id) || _selectedLeftId == null) return;

    final leftId = _selectedLeftId!;
    if (leftId == rightPair.id) {
      setState(() {
        _matchedIds.add(leftId);
        _selectedLeftId = null;
        _errorLeftId = null;
        _errorRightId = null;
      });
      widget.onPairsChanged?.call({
        for (final id in _matchedIds) id: id,
      });
      if (_matchedIds.length == widget.content.pairs.length) {
        widget.onAnswerEvaluated?.call(true);
      }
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

  int _pairBadgeNumber(String pairId, {required bool isLeft}) {
    if (isLeft) {
      final index = _examPairs.keys.toList().indexOf(pairId);
      return index >= 0 ? index + 1 : 0;
    }
    final entry = _examPairs.entries.where((e) => e.value == pairId).firstOrNull;
    if (entry == null) return 0;
    return _examPairs.keys.toList().indexOf(entry.key) + 1;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final submitted = widget.isSubmitted ?? widget.examSubmitted;
    final locked = widget.isLocked ?? (widget.examMode && submitted);
    final allMatched =
        !widget.examMode &&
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
          if (widget.examMode && !submitted) ...[
            const SizedBox(height: 4),
            Text(
              '${LocaleController.instance.strings.t('Conecta cada elemento')} (${_examPairs.length}/${widget.content.pairs.length})',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  children: _leftItems.map((pair) {
                    final badge = widget.examMode
                        ? _pairBadgeNumber(pair.id, isLeft: true)
                        : 0;
                    final isMatched = widget.examMode
                        ? (submitted && _examPairs[pair.id] == pair.id)
                        : _matchedIds.contains(pair.id);
                    final isError = widget.examMode
                        ? (submitted && _examPairs[pair.id] != pair.id)
                        : _errorLeftId == pair.id;
                    final isSelected = _selectedLeftId == pair.id;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _MatchingTile(
                        isMatched: isMatched,
                        isSelected: isSelected,
                        isError: isError,
                        isExamPaired:
                            widget.examMode && !submitted && badge > 0,
                        examBadge: badge > 0 ? badge : null,
                        locked: locked || (!widget.examMode && isMatched),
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
                    final badge = widget.examMode
                        ? _pairBadgeNumber(pair.id, isLeft: false)
                        : 0;
                    final pairedLeftId = _examPairs.entries
                        .where((e) => e.value == pair.id)
                        .map((e) => e.key)
                        .firstOrNull;
                    final isMatched = widget.examMode
                        ? (submitted && pairedLeftId == pair.id)
                        : _matchedIds.contains(pair.id);
                    final isError = widget.examMode
                        ? (submitted && pairedLeftId != pair.id)
                        : _errorRightId == pair.id;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _MatchingTile(
                        isMatched: isMatched,
                        isSelected: false,
                        isError: isError,
                        isExamPaired:
                            widget.examMode && !submitted && badge > 0,
                        examBadge: badge > 0 ? badge : null,
                        locked: locked || (!widget.examMode && isMatched),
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
                  Icon(
                    Icons.celebration_outlined,
                    color: Colors.green.shade800,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      LocaleController.instance.strings.t('¡Todos los pares conectados!'),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.green.shade900,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _resetGame,
                    icon: const Icon(Icons.refresh),
                    label: Text(LocaleController.instance.strings.t('Reiniciar')),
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
  final bool isExamPaired;
  final int? examBadge;
  final bool locked;
  final VoidCallback onTap;
  final Widget child;

  const _MatchingTile({
    required this.isMatched,
    required this.isSelected,
    required this.isError,
    this.isExamPaired = false,
    this.examBadge,
    required this.locked,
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
    } else if (isExamPaired) {
      borderColor = colorScheme.secondary;
      fillColor = colorScheme.secondaryContainer.withValues(alpha: 0.35);
    }

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: locked ? null : onTap,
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
            width: (isMatched || isSelected || isError || isExamPaired)
                ? 1.8
                : 1,
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            child,
            if (examBadge != null)
              Positioned(
                top: 0,
                right: 0,
                child: CircleAvatar(
                  radius: 10,
                  backgroundColor: colorScheme.primary,
                  child: Text(
                    '$examBadge',
                    style: TextStyle(
                      fontSize: 11,
                      color: colorScheme.onPrimary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        ),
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
