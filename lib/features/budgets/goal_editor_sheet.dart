import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../models/savings_goal_model.dart';
import '../../providers/finance_provider.dart';
import '../../widgets/category_icon.dart';

class GoalEditorSheet extends StatefulWidget {
  final SavingsGoalModel? existing;

  const GoalEditorSheet({super.key, this.existing});

  static Future<void> show(BuildContext context, {SavingsGoalModel? existing}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => GoalEditorSheet(existing: existing),
    );
  }

  @override
  State<GoalEditorSheet> createState() => _GoalEditorSheetState();
}

class _GoalEditorSheetState extends State<GoalEditorSheet> {
  final _titleController = TextEditingController();
  final _targetController = TextEditingController();
  final _savedController = TextEditingController();
  final _picker = ImagePicker();
  final _uuid = const Uuid();

  static const _palette = [
    0xFF6366F1,
    0xFF10B981,
    0xFFF59E0B,
    0xFFEC4899,
    0xFF0EA5E9,
    0xFFF43F5E,
  ];
  static const _icons = [
    'laptop_mac',
    'flight',
    'two_wheeler',
    'home',
    'shield',
    'savings',
  ];

  late int _colorValue;
  late String _iconKey;
  String? _coverPath;

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    if (ex != null) {
      _titleController.text = ex.title;
      _targetController.text = ex.targetAmount.toStringAsFixed(0);
      _savedController.text = ex.savedAmount.toStringAsFixed(0);
      _colorValue = ex.colorValue;
      _iconKey = ex.iconKey;
      _coverPath = ex.coverImagePath;
    } else {
      _colorValue = _palette.first;
      _iconKey = _icons.first;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _targetController.dispose();
    _savedController.dispose();
    super.dispose();
  }

  Future<void> _pickCover() async {
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
      );
      if (file != null && mounted) {
        setState(() => _coverPath = file.path);
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open gallery.')),
      );
    }
  }

  Future<void> _save() async {
    final title = _titleController.text.trim();
    final target = double.tryParse(_targetController.text.replaceAll(',', '')) ?? 0;
    final saved = double.tryParse(_savedController.text.replaceAll(',', '')) ?? 0;

    if (title.isEmpty || target <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a goal title and valid target.')),
      );
      return;
    }

    final goal = SavingsGoalModel(
      id: widget.existing?.id ?? _uuid.v4(),
      title: title,
      targetAmount: target,
      savedAmount: saved.clamp(0.0, double.infinity),
      targetDate: widget.existing?.targetDate,
      coverImagePath: _coverPath,
      colorValue: _colorValue,
      iconKey: _iconKey,
      createdAt: widget.existing?.createdAt ?? DateTime.now(),
    );

    await context.read<FinanceProvider>().saveGoal(goal);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 14,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              widget.existing != null ? 'Edit Savings Goal' : 'New Savings Goal',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 14),
            // Cover image picker
            InkWell(
              onTap: _pickCover,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                height: 120,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Color(_colorValue).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Color(_colorValue).withValues(alpha: 0.4),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: _coverPath != null && File(_coverPath!).existsSync()
                    ? Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.file(File(_coverPath!), fit: BoxFit.cover),
                          Positioned(
                            right: 8,
                            top: 8,
                            child: IconButton.filled(
                              onPressed: () =>
                                  setState(() => _coverPath = null),
                              icon: const Icon(Icons.close_rounded, size: 18),
                            ),
                          ),
                        ],
                      )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.add_photo_alternate_rounded,
                            size: 32,
                            color: Color(_colorValue),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Add custom cover photo (optional)',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _titleController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Goal name (e.g., Laptop, Trip)',
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _targetController,
                    keyboardType: TextInputType.number,
                    decoration:
                        const InputDecoration(labelText: 'Target (LKR)'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _savedController,
                    keyboardType: TextInputType.number,
                    decoration:
                        const InputDecoration(labelText: 'Saved so far'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              children: _palette.map((c) {
                final selected = c == _colorValue;
                return GestureDetector(
                  onTap: () => setState(() => _colorValue = c),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: Color(c),
                      shape: BoxShape.circle,
                      border: selected
                          ? Border.all(
                              color: theme.colorScheme.onSurface,
                              width: 3,
                            )
                          : null,
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: _icons.map((k) {
                final selected = k == _iconKey;
                return ChoiceChip(
                  selected: selected,
                  onSelected: (_) => setState(() => _iconKey = k),
                  label: Icon(
                    iconForKey(k),
                    size: 18,
                    color: selected ? Colors.white : Color(_colorValue),
                  ),
                  selectedColor: Color(_colorValue),
                );
              }).toList(),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: _save,
                child: const Text('Save Goal'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
