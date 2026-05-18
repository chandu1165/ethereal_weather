import 'package:flutter/material.dart';

class EditorialLoading extends StatelessWidget {
  const EditorialLoading({super.key, this.label = 'Loading weather'});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      children: [
        Text(
          label.toUpperCase(),
          style: Theme.of(
            context,
          ).textTheme.labelSmall?.copyWith(color: colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 18),
        _LoadingLine(widthFactor: 0.82),
        const SizedBox(height: 10),
        _LoadingLine(widthFactor: 0.46),
        const SizedBox(height: 48),
        _LoadingLine(widthFactor: 0.36, height: 88),
        const SizedBox(height: 36),
        _LoadingLine(widthFactor: 0.68, height: 42),
        const SizedBox(height: 54),
        Row(
          children: const [
            Expanded(child: _LoadingLine(height: 64)),
            SizedBox(width: 12),
            Expanded(child: _LoadingLine(height: 64)),
            SizedBox(width: 12),
            Expanded(child: _LoadingLine(height: 64)),
          ],
        ),
      ],
    );
  }
}

class _LoadingLine extends StatelessWidget {
  const _LoadingLine({this.widthFactor = 1, this.height = 12});

  final double widthFactor;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return FractionallySizedBox(
      alignment: Alignment.centerLeft,
      widthFactor: widthFactor,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          border: Border.all(color: colorScheme.outlineVariant, width: 0.5),
          color: colorScheme.surface,
        ),
      ),
    );
  }
}
