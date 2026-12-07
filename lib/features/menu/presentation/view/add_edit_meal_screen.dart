import 'package:goodfood_ecosystem/core/theme/light_colors.dart';
import 'dart:async';

import 'package:camera/camera.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/widgets/app_button.dart';
import '../../../../core/localization/goodfood_localizations.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../data/models/meal_model.dart';
import '../../data/repositories/menu_repository.dart';
import '../../data/services/meal_image_storage_service.dart';
import '../view_model/menu_management_cubit.dart';
import '../view_model/menu_management_state.dart';
import '../widgets/meal_image.dart';
import '../widgets/meal_customization_picker.dart';
import '../widgets/menu_palette.dart';
import 'menu_management_screen.dart';

enum _MealImageSource { camera, device }

class AddEditMealScreen extends StatefulWidget {
  const AddEditMealScreen({super.key, this.meal});

  final MealModel? meal;

  @override
  State<AddEditMealScreen> createState() => _AddEditMealScreenState();
}

class _AddEditMealScreenState extends State<AddEditMealScreen> {
  static const _minMealNameLength = 3;
  static const _maxMealNameLength = 60;
  static const _maxDescriptionLength = 500;
  static const _maxImageUrlLength = 2048;
  static const _maxPrice = 99999.99;
  static final _pricePattern = RegExp(r'^\d{0,5}(?:\.\d{0,2})?$');

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _priceController;
  late final TextEditingController _imageUrlController;
  late final TextEditingController _sizeOptionsController;
  late final TextEditingController _spiceOptionsController;
  late final TextEditingController _advancedOptionsController;

  late MealCategory _category;
  late bool _isAvailable;
  final Set<String> _visibleOptionGroups = <String>{};
  String? _localImagePath;
  String? _localImageName;
  bool _hasManualImageUrlEdit = false;
  bool _isSaving = false;
  String? _saveError;
  bool _isUploadingImage = false;
  bool _isCategoryExpanded = false;
  final Map<String, Set<String>> _selectedTemplateOptions = {};

  bool get _isEditing => widget.meal != null;

  @override
  void initState() {
    super.initState();
    final meal = widget.meal;
    _nameController = TextEditingController(text: meal?.name ?? '');
    _descriptionController = TextEditingController(
      text: meal?.description ?? '',
    );
    _priceController = TextEditingController(
      text: meal == null ? '' : meal.price.toStringAsFixed(2),
    );
    _imageUrlController = TextEditingController(text: meal?.imageUrl ?? '');
    String optionText(String group) {
      for (final found in meal?.customizationGroups ?? const <MealOptionGroup>[]) {
        if (found.name.toLowerCase() == group.toLowerCase()) {
          return found.options.map((o) => o.priceAdjustment == 0 ? o.name : '${o.name}:${o.priceAdjustment}').join(', ');
        }
      }
      return '';
    }
    _sizeOptionsController = TextEditingController(text: optionText('Size'));
    _spiceOptionsController = TextEditingController(text: optionText('Spice Level'));
    final legacyNames = {'size', 'spice level'};
    _advancedOptionsController = TextEditingController(
      text: (meal?.customizationGroups ?? const <MealOptionGroup>[])
          .where((g) => !legacyNames.contains(g.name.toLowerCase()))
          .map((g) => '${g.name} | ${g.selectionType.name} | ${g.required ? 'required' : 'optional'} | ${g.minSelections} | ${g.maxSelections} | ${g.options.map((o) => o.priceAdjustment == 0 ? o.name : '${o.name}:${o.priceAdjustment}').join(', ')}')
          .join('\n'),
    );
    _localImagePath = meal?.localImagePath;
    _localImageName = meal?.localImageName;
    _category = meal?.category ?? MealCategory.mainCourse;
    if (meal?.customizationConfigured == true) {
      _visibleOptionGroups.addAll(meal!.customizationGroups.map((group) => group.name));
      for (final group in meal.customizationGroups) {
        _selectedTemplateOptions[group.name] =
            group.options.map((option) => option.name).toSet();
      }
    }
    _isAvailable = meal?.isAvailable ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _imageUrlController.dispose();
    _sizeOptionsController.dispose();
    _spiceOptionsController.dispose();
    _advancedOptionsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    try {
      context.read<MenuManagementCubit>();
    } catch (_) {
      return _buildScaffold();
    }
    return BlocListener<MenuManagementCubit, MenuManagementState>(
      listenWhen: (previous, current) =>
          previous.meals != current.meals || current.message != null,
      listener: (context, state) {
        final message = state.message;
        if (message != null &&
            !_isSaving &&
            ModalRoute.of(context)?.isCurrent != false) {
          showAppSnackBar(
            context,
            message: message,
            kind: FeedbackKind.warning,
          );
        }
        final meal = widget.meal;
        if (meal == null) return;
        for (final updatedMeal in state.meals) {
          if (updatedMeal.id == meal.id &&
              updatedMeal.localImagePath == null &&
              updatedMeal.imageUrl != _imageUrlController.text &&
              !_hasManualImageUrlEdit) {
            _imageUrlController.text = updatedMeal.imageUrl;
            _hasManualImageUrlEdit = false;
            setState(() {
              _localImagePath = null;
              _localImageName = null;
            });
            return;
          }
        }
      },
      child: _buildScaffold(),
    );
  }

  Widget _buildScaffold() {
    return Scaffold(
      backgroundColor: MenuPalette.bg.inTheme(context, LightColors.background),
      appBar: AppBar(
        
        backgroundColor: MenuPalette.bg.inTheme(
          context,
          LightColors.background,
        ),
        foregroundColor: Colors.white.inTheme(context, LightColors.text),
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: AppText(_isEditing ? 'Edit Meal' : 'Add New Meal'),
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 260;
            final horizontalPadding = constraints.maxWidth < 260
                ? 8.0
                : constraints.maxWidth < 400
                ? 12.0
                : 16.0;
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Form(
                  key: _formKey,
                  autovalidateMode: AutovalidateMode.onUnfocus,
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      8,
                      horizontalPadding,
                      24,
                    ),
                    children: [
                      AppButton(
                        onPressed: _isSaving ? null : _viewProducts,
                        icon: Icons.inventory_2_outlined,
                        variant: AppButtonVariant.outlined,
                        foregroundColor: MenuPalette.gold.inTheme(
                          context,
                          LightColors.goldText,
                        ),
                        borderColor: MenuPalette.goldDark.inTheme(
                          context,
                          LightColors.gold,
                        ),
                        minimumHeight: 46,
                        child: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('View saved products'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _imageUrlCard(compact: compact),
                      const SizedBox(height: 14),
                      _fieldLabel('Meal Name'),
                      TextFormField(
                        key: const ValueKey('meal-name'),
                        controller: _nameController,
                        maxLength: _maxMealNameLength,
                        inputFormatters: [
                          LengthLimitingTextInputFormatter(_maxMealNameLength),
                        ],
                        textCapitalization: TextCapitalization.words,
                        style: _inputTextStyle.inTheme(
                          context,
                          LightColors.text,
                        ),
                        decoration: _decoration(
                          hint: 'e.g. Grilled Chicken',
                          compact: compact,
                        ),
                        validator: (value) {
                          final name = value?.trim() ?? '';
                          if (name.length < _minMealNameLength) {
                            return 'Meal name must be at least 3 characters.';
                          }
                          if (name.length > _maxMealNameLength) {
                            return 'Meal name must be 60 characters or fewer.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      _fieldLabel('Category'),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => setState(
                                () => _isCategoryExpanded = !_isCategoryExpanded,
                              ),
                              child: InputDecorator(
                                decoration: _decoration(compact: compact),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        _category.label,
                                        style: _inputTextStyle.inTheme(
                                          context,
                                          LightColors.text,
                                        ),
                                      ),
                                    ),
                                    Icon(
                                      _isCategoryExpanded
                                          ? Icons.keyboard_arrow_up_rounded
                                          : Icons.keyboard_arrow_down_rounded,
                                      color: MenuPalette.muted.inTheme(
                                        context,
                                        LightColors.secondaryText,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          if (_isCategoryExpanded) ...[
                            const SizedBox(height: 6),
                            Container(
                              decoration: BoxDecoration(
                                color: MenuPalette.surface.inTheme(
                                  context,
                                  LightColors.surface,
                                ),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: MenuPalette.border.inTheme(
                                    context,
                                    LightColors.border,
                                  ),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: .22),
                                    blurRadius: 12,
                                    offset: const Offset(0, 5),
                                  ),
                                ],
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (final category in MealCategory.values)
                                    ListTile(
                                      dense: true,
                                      visualDensity: VisualDensity.compact,
                                      title: Text(
                                        category.label,
                                        style: _inputTextStyle.inTheme(
                                          context,
                                          LightColors.text,
                                        ),
                                      ),
                                      trailing: category == _category
                                          ? Icon(
                                              Icons.check_rounded,
                                              color: MenuPalette.gold.inTheme(
                                                context,
                                                LightColors.goldText,
                                              ),
                                            )
                                          : null,
                                      onTap: () {
                                        setState(() {
                                          _category = category;
                                          _visibleOptionGroups.clear();
                                          _selectedTemplateOptions.clear();
                                          _isCategoryExpanded = false;
                                        });
                                      },
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 12),
                      _fieldLabel('Description'),
                      TextFormField(
                        key: const ValueKey('meal-description'),
                        controller: _descriptionController,
                        maxLength: _maxDescriptionLength,
                        inputFormatters: [
                          LengthLimitingTextInputFormatter(
                            _maxDescriptionLength,
                          ),
                        ],
                        minLines: 2,
                        maxLines: 4,
                        textCapitalization: TextCapitalization.sentences,
                        style: _inputTextStyle.inTheme(
                          context,
                          LightColors.text,
                        ),
                        decoration: _decoration(
                          hint: 'Enter meal description...',
                          compact: compact,
                        ),
                        validator: (value) {
                          if ((value?.length ?? 0) > _maxDescriptionLength) {
                            return 'Description must be 500 characters or fewer.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      _fieldLabel('Price'),
                      TextFormField(
                        key: const ValueKey('meal-price'),
                        controller: _priceController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          TextInputFormatter.withFunction((oldValue, newValue) {
                            return _pricePattern.hasMatch(newValue.text)
                                ? newValue
                                : oldValue;
                          }),
                        ],
                        style: _inputTextStyle.inTheme(
                          context,
                          LightColors.text,
                        ),
                        decoration: _decoration(hint: '0.00', compact: compact),
                        validator: (value) {
                          final text = value?.trim() ?? '';
                          final price = double.tryParse(
                            text.startsWith('.') ? '0$text' : text,
                          );
                          if (price == null || !price.isFinite || price < 0) {
                            return context.tr('Enter a valid price.');
                          }
                          if (price > _maxPrice ||
                              !_pricePattern.hasMatch(text)) {
                            return context.tr(
                              'Price must be at most 99,999.99.',
                            );
                          }
                          if (price > _maxPrice ||
                              !_pricePattern.hasMatch(text)) {
                            return 'Price must be at most 99,999.99.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      _categoryOptionsSection(),
                      const SizedBox(height: 12),
                      _fieldLabel('Additional custom options (optional)'),
                      TextFormField(
                        controller: _advancedOptionsController,
                        minLines: 3,
                        maxLines: 7,
                        style: _inputTextStyle.inTheme(context, LightColors.text),
                        decoration: _decoration(
                          hint: 'One group per line:\nSugar Level | single | optional | 0 | 1 | No Sugar, Less Sugar, Regular\nExtras | multiple | optional | 0 | 2 | Extra Cheese:2, Extra Sauce:1',
                          compact: compact,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'Format: Group | single/multiple | required/optional | min | max | Option:extra price, ...',
                        style: TextStyle(fontSize: 10, color: MenuPalette.muted.inTheme(context, LightColors.secondaryText)),
                      ),
                      const SizedBox(height: 12),
                      _availabilitySelector(),
                      const SizedBox(height: 18),
                      if (_saveError != null) ...[
                        AppInlineFeedback(_saveError!),
                        const SizedBox(height: 10),
                      ],
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final buttons = [
                            AppButton(
                              onPressed: _isSaving
                                  ? null
                                  : () => Navigator.pop(context),
                              variant: AppButtonVariant.outlined,
                              foregroundColor: MenuPalette.gold.inTheme(
                                context,
                                LightColors.goldText,
                              ),
                              borderColor: MenuPalette.goldDark.inTheme(
                                context,
                                LightColors.gold,
                              ),
                              minimumHeight: 48,
                              child: const FittedBox(
                                fit: BoxFit.scaleDown,
                                child: AppText('Cancel'),
                              ),
                            ),
                            AppButton(
                              onPressed: _isSaving || _isUploadingImage
                                  ? null
                                  : _save,
                              foregroundColor: Colors.black.inTheme(
                                context,
                                LightColors.onGold,
                              ),
                              backgroundColor: MenuPalette.gold.inTheme(
                                context,
                                LightColors.gold,
                              ),
                              minimumHeight: 48,
                              isLoading: _isSaving,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  _isEditing ? 'Save Changes' : 'Save Meal',
                                ),
                              ),
                            ),
                          ];
                          if (constraints.maxWidth < 360) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                buttons[1],
                                const SizedBox(height: 8),
                                buttons[0],
                              ],
                            );
                          }
                          return Row(
                            children: [
                              Expanded(child: buttons[0]),
                              const SizedBox(width: 12),
                              Expanded(child: buttons[1]),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  List<MealOptionGroup> get _categoryOptionTemplates => mealWithDefaultChoices(
    MealModel(
      id: 'option-template',
      name: 'Option template',
      category: _category,
      price: 0,
      imageUrl: '',
    ),
  ).customizationGroups;

  Widget _categoryOptionsSection() {
    final groups = _categoryOptionTemplates;
    final muted = MenuPalette.muted.inTheme(context, LightColors.secondaryText);
    final surface = MenuPalette.surface.inTheme(context, LightColors.surface);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: MenuPalette.border.inTheme(context, LightColors.border),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _fieldLabel('Customer options'),
          Text(
            'Preset choices for ${_category.label}. Enable a group, then choose the exact options customers can select.',
            style: TextStyle(color: muted, fontSize: 12),
          ),
          const SizedBox(height: 8),
          for (final group in groups) ...[
            CheckboxListTile(
              key: ValueKey('customer-option-${_category.key}-${group.name}'),
              value: _visibleOptionGroups.contains(group.name),
              onChanged: (checked) => setState(() {
                if (checked == true) {
                  _visibleOptionGroups.add(group.name);
                  _selectedTemplateOptions.putIfAbsent(
                    group.name,
                    () => group.options.map((option) => option.name).toSet(),
                  );
                } else {
                  _visibleOptionGroups.remove(group.name);
                }
              }),
              dense: true,
              contentPadding: EdgeInsets.zero,
              activeColor: MenuPalette.gold.inTheme(context, LightColors.gold),
              title: Text(
                group.name,
                style: _inputTextStyle.inTheme(context, LightColors.text),
              ),
              subtitle: Text(
                '${group.required ? 'Required' : 'Optional'} • ${group.selectionType == MealSelectionType.multiple ? 'Multiple choice' : 'Single choice'}',
                style: TextStyle(color: muted, fontSize: 11),
              ),
              controlAffinity: ListTileControlAffinity.leading,
            ),
            if (_visibleOptionGroups.contains(group.name))
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: 42,
                  end: 4,
                  bottom: 10,
                ),
                child: Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    for (final option in group.options)
                      Builder(
                        builder: (context) {
                          final selected = (_selectedTemplateOptions[group.name] ??
                                  group.options.map((o) => o.name).toSet())
                              .contains(option.name);
                          return FilterChip(
                            label: Text(
                              option.priceAdjustment == 0
                                  ? option.name
                                  : '${option.name} (+${option.priceAdjustment.toStringAsFixed(0)})',
                            ),
                            selected: selected,
                            showCheckmark: true,
                            onSelected: (value) => setState(() {
                              final choices = _selectedTemplateOptions.putIfAbsent(
                                group.name,
                                () => group.options.map((o) => o.name).toSet(),
                              );
                              if (value) {
                                choices.add(option.name);
                              } else if (choices.length > 1) {
                                choices.remove(option.name);
                              }
                            }),
                            selectedColor: MenuPalette.gold.withValues(alpha: .18),
                            backgroundColor: MenuPalette.bg.inTheme(
                              context,
                              LightColors.background,
                            ),
                            side: BorderSide(
                              color: selected
                                  ? MenuPalette.gold.inTheme(context, LightColors.gold)
                                  : MenuPalette.border.inTheme(context, LightColors.border),
                            ),
                            labelStyle: TextStyle(
                              color: selected
                                  ? MenuPalette.gold.inTheme(context, LightColors.goldText)
                                  : _inputTextStyle.color,
                              fontSize: 11,
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
          ],
          if (groups.isEmpty)
            Text(
              'No preset options for this category.',
              style: TextStyle(color: muted),
            ),
        ],
      ),
    );
  }

  Widget _imageUrlCard({required bool compact}) {
    return Material(
      color: MenuPalette.surface.inTheme(context, LightColors.surface),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: MenuPalette.border.inTheme(context, LightColors.border),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: EdgeInsets.all(compact ? 6 : 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              key: const ValueKey('meal-image-url'),
              controller: _imageUrlController,
              maxLength: _maxImageUrlLength,
              inputFormatters: [
                LengthLimitingTextInputFormatter(_maxImageUrlLength),
              ],
              keyboardType: TextInputType.url,
              style: _inputTextStyle.inTheme(context, LightColors.text),
              onChanged: (value) {
                _hasManualImageUrlEdit = true;
                if (_localImagePath != null &&
                    value.trim() != (widget.meal?.imageUrl ?? '')) {
                  setState(() {
                    _localImagePath = null;
                    _localImageName = null;
                  });
                }
              },
              decoration:
                  _decoration(
                    hint: 'https://example.com/meal.jpg',
                    compact: compact,
                  ).copyWith(
                    prefixIcon: compact
                        ? null
                        : Icon(
                            Icons.link,
                            color: MenuPalette.muted.inTheme(
                              context,
                              LightColors.secondaryText,
                            ),
                          ),
                    suffixIcon: IconButton(
                      tooltip: context.tr('Clear image URL'),
                      onPressed: () => setState(_imageUrlController.clear),
                      icon: Icon(
                        Icons.close,
                        color: MenuPalette.muted.inTheme(
                          context,
                          LightColors.secondaryText,
                        ),
                      ),
                    ),
                  ),
              validator: _validateImageUrl,
            ),
            SizedBox(height: compact ? 4 : 10),
            AppButton(
              onPressed: _isSaving || _isUploadingImage
                  ? null
                  : _pickAndUploadImage,
              icon: Icons.add_photo_alternate_outlined,
              variant: AppButtonVariant.outlined,
              foregroundColor: MenuPalette.gold.inTheme(
                context,
                LightColors.goldText,
              ),
              borderColor: MenuPalette.goldDark.inTheme(
                context,
                LightColors.gold,
              ),
              minimumHeight: compact ? 32 : 44,
              isLoading: _isUploadingImage,
              tooltip: compact ? 'Choose image' : null,
              child: compact
                  ? const SizedBox.shrink()
                  : Text(
                      _isUploadingImage
                          ? 'Saving image locally...'
                          : 'Choose image',
                    ),
            ),
            SizedBox(height: compact ? 4 : 10),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _imageUrlController,
              builder: (context, value, _) {
                final imageUrl = value.text.trim();
                final localImagePath = _localImagePath;
                return SizedBox(
                  height: compact ? 64 : 104,
                  child: localImagePath == null && imageUrl.isEmpty
                      ? Center(
                          child: AppText(
                            'Image preview will appear here',
                            style: TextStyle(
                              color: MenuPalette.muted.inTheme(
                                context,
                                LightColors.secondaryText,
                              ),
                            ),
                          ),
                        )
                      : MealImage(
                          key: const ValueKey('meal-image-preview'),
                          url: imageUrl,
                          localPath: localImagePath,
                          cacheWidth: 600,
                        ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  String? _validateImageUrl(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    if (text.length > _maxImageUrlLength) {
      return 'Image URL must be 2,048 characters or fewer.';
    }
    final uri = Uri.tryParse(text);
    if (uri == null ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        (uri.scheme != 'http' && uri.scheme != 'https')) {
      return context.tr(
        'Enter a valid image URL starting with http:// or https://.',
      );
    }
    return null;
  }

  Future<void> _pickAndUploadImage() async {
    final source = await showModalBottomSheet<_MealImageSource>(
      context: context,
      backgroundColor: MenuPalette.surface.inTheme(
        context,
        LightColors.surface,
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_supportsCamera)
              ListTile(
                leading: Icon(
                  Icons.camera_alt_outlined,
                  color: MenuPalette.gold.inTheme(
                    context,
                    LightColors.goldText,
                  ),
                ),
                title: Text(
                  'Take a photo',
                  style: TextStyle(
                    color: Colors.white.inTheme(context, LightColors.text),
                  ),
                ),
                onTap: () => Navigator.pop(context, _MealImageSource.camera),
              ),
            ListTile(
              leading: Icon(
                Icons.photo_library_outlined,
                color: MenuPalette.gold.inTheme(context, LightColors.goldText),
              ),
              title: Text(
                'Choose from device',
                style: TextStyle(
                  color: Colors.white.inTheme(context, LightColors.text),
                ),
              ),
              onTap: () => Navigator.pop(context, _MealImageSource.device),
            ),
          ],
        ),
      ),
    );
    if (!mounted || source == null) return;

    setState(() => _isUploadingImage = true);
    try {
      late final PickedMealImage image;
      if (source == _MealImageSource.camera) {
        if (defaultTargetPlatform == TargetPlatform.windows && !kIsWeb) {
          final capturedImage = await Navigator.of(context)
              .push<PickedMealImage>(
                MaterialPageRoute(
                  builder: (_) =>
                      _WindowsCameraScreen(onPickFromDevice: _pickDeviceImage),
                ),
              );
          if (!mounted || capturedImage == null) return;
          image = capturedImage;
        } else {
          final photo = await ImagePicker().pickImage(
            source: ImageSource.camera,
            maxWidth: 1920,
            maxHeight: 1920,
            imageQuality: 85,
          );
          if (!mounted || photo == null) return;
          final extension = _imageExtension(photo.name);
          final bytes = await photo.readAsBytes();
          if (!mounted) return;
          if (extension == null || bytes.isEmpty) {
            showAppSnackBar(
              context,
              kind: FeedbackKind.error,
              message:
                  'The captured image could not be read. Please try again.',
            );
            return;
          }
          image = PickedMealImage(
            bytes: bytes,
            extension: extension,
            fileName: photo.name,
          );
        }
      } else {
        final deviceImage = await _pickDeviceImage();
        if (!mounted || deviceImage == null) return;
        image = deviceImage;
      }

      if (image.bytes.length > ImgBbMealImageStorageService.maxImageSize) {
        showAppSnackBar(
          context,
          message: 'Choose an image smaller than 5 MB.',
          kind: FeedbackKind.warning,
        );
        return;
      }
      if (!const {'jpg', 'jpeg', 'png', 'webp'}.contains(image.extension)) {
        showAppSnackBar(
          context,
          kind: FeedbackKind.error,
          message: 'The selected image could not be read. Please try again.',
        );
        return;
      }

      final cubit = context.read<MenuManagementCubit>();
      final localImagePath = await cubit.saveImageLocally(image);
      if (!mounted) return;
      setState(() {
        _localImagePath = localImagePath;
        _localImageName = image.fileName;
      });
      _hasManualImageUrlEdit = false;

      final meal = widget.meal;
      if (meal == null) {
        showAppSnackBar(
          context,
          message: 'Image selected. Save the meal to upload it.',
        );
        return;
      }

      final result = await cubit.stageMealImage(
        meal.id,
        localImagePath,
        fileName: image.fileName ?? 'meal.${image.extension}',
        meal: meal,
      );
      if (!mounted || result == MealSaveResult.failed) return;
      showAppSnackBar(
        context,
        kind: result == MealSaveResult.saved
            ? FeedbackKind.success
            : FeedbackKind.warning,
        message: result == MealSaveResult.saved
            ? 'Image uploaded and product updated successfully.'
            : cubit.syncErrorMessage ??
                  'Image saved on this device. It will upload when internet is available.',
      );
    } catch (error, stackTrace) {
      debugPrint('Meal image staging failed: $error\n$stackTrace');
      if (mounted) {
        showAppSnackBar(
          context,
          kind: FeedbackKind.error,
          message: error is StateError || error is MenuFailure
              ? error.toString()
              : source == _MealImageSource.camera
              ? 'Could not capture the image. Check camera permission and try again.'
              : 'Could not save the image. Check device storage and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingImage = false);
    }
  }

  Widget _availabilitySelector() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final options = [
          _availabilityOption(label: 'Visible', value: true),
          _availabilityOption(label: 'Hidden', value: false),
        ];
        if (constraints.maxWidth < 340) {
          return Column(
            children: [options[0], const SizedBox(height: 8), options[1]],
          );
        }
        return Row(
          children: [
            Expanded(child: options[0]),
            const SizedBox(width: 8),
            Expanded(child: options[1]),
          ],
        );
      },
    );
  }

  Widget _availabilityOption({required String label, required bool value}) {
    final selected = _isAvailable == value;
    return Material(
      color: MenuPalette.surface.inTheme(context, LightColors.surface),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() => _isAvailable = value),
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? MenuPalette.goldDark.inTheme(context, LightColors.gold)
                  : MenuPalette.border.inTheme(context, LightColors.border),
            ),
          ),
          child: Row(
            children: [
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
                size: 18,
                color: selected
                    ? MenuPalette.success.inTheme(context, LightColors.success)
                    : MenuPalette.muted.inTheme(
                        context,
                        LightColors.secondaryText,
                      ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: AppText(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: MenuPalette.muted.inTheme(
                      context,
                      LightColors.secondaryText,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fieldLabel(String text) => Padding(
    padding: const EdgeInsetsDirectional.only(start: 2, bottom: 5),
    child: AppText(
      text,
      style: TextStyle(
        color: Colors.white.inTheme(context, LightColors.text),
        fontSize: 14,
      ),
    ),
  );

  static const _inputTextStyle = TextStyle(color: Colors.white);

  InputDecoration _decoration({String? hint, bool compact = false}) =>
      InputDecoration(
        hintText: hint == null ? null : context.tr(hint),
        hintStyle: TextStyle(
          color: MenuPalette.muted.inTheme(context, LightColors.secondaryText),
        ),
        filled: true,
        fillColor: MenuPalette.surface.inTheme(context, LightColors.surface),
        contentPadding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 14,
          vertical: 13,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: MenuPalette.border.inTheme(context, LightColors.border),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: MenuPalette.border.inTheme(context, LightColors.border),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: MenuPalette.gold.inTheme(context, LightColors.goldText),
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: Colors.redAccent.inTheme(context, LightColors.error),
          ),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: Colors.redAccent.inTheme(context, LightColors.error),
          ),
        ),
      );

  void _viewProducts() {
    final cubit = context.read<MenuManagementCubit>();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MenuManagementScreen(
          repository: cubit.repository,
          existingCubit: cubit,
        ),
      ),
    );
  }

  List<MealOption> _parseOptions(String raw) => raw.split(',')
      .map((part) => part.trim()).where((part) => part.isNotEmpty).map((part) {
        final pieces = part.split(':');
        final double adjustment = pieces.length > 1 ? double.tryParse(pieces.last.trim()) ?? 0.0 : 0.0;
        final name = pieces.length > 1 ? pieces.sublist(0, pieces.length - 1).join(':').trim() : part;
        return MealOption(name: name, priceAdjustment: adjustment);
      }).where((option) => option.name.isNotEmpty).toList();

  List<MealOptionGroup> _parseAdvancedGroups(String raw) {
    final groups = <MealOptionGroup>[];
    for (final line in raw.split('\n')) {
      final parts = line.split('|').map((part) => part.trim()).toList();
      if (parts.length < 6 || parts[0].isEmpty) continue;
      final type = parts[1].toLowerCase() == 'multiple'
          ? MealSelectionType.multiple
          : MealSelectionType.single;
      final requestedRequired = parts[2].toLowerCase() == 'required';
      final min = int.tryParse(parts[3]) ?? (requestedRequired ? 1 : 0);
      final required = requestedRequired || min > 0;
      final max = int.tryParse(parts[4]) ?? (type == MealSelectionType.single ? 1 : 99);
      final options = _parseOptions(parts.sublist(5).join('|'));
      if (options.isEmpty) continue;
      groups.add(MealOptionGroup(
        name: parts[0],
        required: required,
        selectionType: type,
        minSelections: min.clamp(0, options.length).toInt(),
        maxSelections: max.clamp(min.clamp(0, options.length), options.length).toInt(),
        options: options,
      ));
    }
    return groups;
  }

  Future<void> _save() async {
    if (_isUploadingImage || _isSaving) return;
    setState(() => _saveError = null);
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    clearAppSnackBars(context);
    final previous = widget.meal;
    final menuManagementCubit = context.read<MenuManagementCubit>();
    setState(() => _isSaving = true);

    try {
      final meal = MealModel(
        id: previous?.id ?? '',
        name: _nameController.text.trim(),
        category: _category,
        price: double.parse(_priceController.text.trim()),
        imageUrl: _imageUrlController.text.trim(),
        description: _descriptionController.text.trim(),
        isAvailable: _isAvailable,
        localImagePath: _localImagePath,
        localImageName: _localImageName,
        customizationConfigured: true,
        customizationGroups: [
          ..._categoryOptionTemplates
              .where((group) => _visibleOptionGroups.contains(group.name))
              .map((group) {
                final selectedNames = _selectedTemplateOptions[group.name] ??
                    group.options.map((option) => option.name).toSet();
                final options = group.options
                    .where((option) => selectedNames.contains(option.name))
                    .toList();
                final minSelections = group.minSelections.clamp(0, options.length).toInt();
                return MealOptionGroup(
                  name: group.name,
                  options: options,
                  required: group.required && options.isNotEmpty,
                  selectionType: group.selectionType,
                  minSelections: minSelections,
                  maxSelections: group.maxSelections
                      .clamp(minSelections, options.length)
                      .toInt(),
                );
              }),
          ..._parseAdvancedGroups(_advancedOptionsController.text),
        ],
        ratingAverage: previous?.ratingAverage ?? 0,
        ratingCount: previous?.ratingCount ?? 0,
      );

      final saveResult = await menuManagementCubit.save(
        meal,
        onFailure: (message) => _saveError = message,
      );
      if (!mounted) return;
      if (saveResult == MealSaveResult.failed) {
        _saveError ??=
            'Could not save the meal. Check Firebase setup and try again.';
        return;
      }
      if (saveResult == MealSaveResult.saved) {
        showAppSnackBar(
          context,
          message: previous == null
              ? 'Meal added successfully.'
              : 'Meal updated successfully.',
          kind: FeedbackKind.success,
        );
      } else {
        showAppSnackBar(
          context,
          message:
              menuManagementCubit.syncErrorMessage ??
              'Saved on this device. It will sync when internet is available.',
          kind: FeedbackKind.warning,
        );
      }
      Navigator.of(context).pop();
    } catch (error, stackTrace) {
      debugPrint('Meal save failed: $error\n$stackTrace');
      _saveError =
          'Could not save the meal. Check Firebase setup and try again.';
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  bool get _supportsCamera =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.windows;

  Future<PickedMealImage?> _pickDeviceImage() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'],
    );
    if (!mounted || file == null) return null;

    final size = await file.length();
    if (!mounted) return null;
    if (size == null || size == 0) {
      showAppSnackBar(
        context,
        kind: FeedbackKind.error,
        message: 'The selected image could not be read. Please try again.',
      );
      return null;
    }
    if (size > ImgBbMealImageStorageService.maxImageSize) {
      showAppSnackBar(
        context,
        message: 'Choose an image smaller than 5 MB.',
        kind: FeedbackKind.warning,
      );
      return null;
    }
    final extension = file.extension?.toLowerCase();
    final bytes = await file.readAsBytes();
    if (!mounted) return null;
    if (extension == null || bytes.isEmpty) {
      showAppSnackBar(
        context,
        kind: FeedbackKind.error,
        message: 'The selected image could not be read. Please try again.',
      );
      return null;
    }
    return PickedMealImage(
      bytes: bytes,
      extension: extension,
      fileName: file.name,
    );
  }

  String? _imageExtension(String fileName) {
    final dot = fileName.lastIndexOf('.');
    if (dot < 0 || dot == fileName.length - 1) return null;
    return fileName.substring(dot + 1).toLowerCase();
  }
}

class _WindowsCameraScreen extends StatefulWidget {
  const _WindowsCameraScreen({required this.onPickFromDevice});

  final Future<PickedMealImage?> Function() onPickFromDevice;

  @override
  State<_WindowsCameraScreen> createState() => _WindowsCameraScreenState();
}

class _WindowsCameraScreenState extends State<_WindowsCameraScreen> {
  CameraController? _controller;
  String? _errorMessage;
  bool _cameraPermissionDenied = false;
  bool _isOpeningSettings = false;
  bool _isTakingPhoto = false;

  @override
  void initState() {
    super.initState();
    unawaited(_initializeCamera());
  }

  Future<void> _initializeCamera() async {
    if (_controller != null) {
      final oldController = _controller;
      _controller = null;
      await oldController?.dispose();
    }

    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        _showCameraError('No camera was found on this device.');
        return;
      }
      final camera = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        camera,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      _controller = controller;
      await controller.initialize();
      if (mounted) setState(() {});
    } on CameraException catch (error) {
      _showCameraError(
        error.description ?? error.code,
        permissionDenied: _isCameraPermissionError(error),
      );
    } on Exception catch (error) {
      _showCameraError(error.toString());
    }
  }

  bool _isCameraPermissionError(CameraException error) =>
      error.code.toLowerCase() == 'cameraaccessdenied';

  void _showCameraError(String message, {bool permissionDenied = false}) {
    if (!mounted) return;
    setState(() {
      _errorMessage = message;
      _cameraPermissionDenied = permissionDenied;
    });
  }

  Future<void> _openCameraSettings() async {
    if (_isOpeningSettings) return;
    setState(() => _isOpeningSettings = true);
    try {
      final opened = await launchUrl(
        Uri.parse('ms-settings:privacy-webcam'),
        mode: LaunchMode.externalApplication,
      );
      if (!opened && mounted) {
        showAppSnackBar(
          context,
          kind: FeedbackKind.error,
          message:
              'Could not open Windows settings. Go to Settings > Privacy & security > Camera.',
        );
      }
    } catch (error) {
      if (mounted) {
        showAppSnackBar(
          context,
          kind: FeedbackKind.error,
          message:
              'Could not open Windows settings. Go to Settings > Privacy & security > Camera.',
        );
      }
    } finally {
      if (mounted) setState(() => _isOpeningSettings = false);
    }
  }

  Future<void> _takePhoto() async {
    final controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        _isTakingPhoto) {
      return;
    }
    setState(() => _isTakingPhoto = true);
    try {
      final photo = await controller.takePicture();
      final bytes = await photo.readAsBytes();
      if (!mounted) return;
      if (bytes.isEmpty) {
        _showCameraError('The captured image could not be read.');
        return;
      }
      Navigator.of(context).pop(
        PickedMealImage(bytes: bytes, extension: 'jpg', fileName: photo.name),
      );
    } on CameraException catch (error) {
      _showCameraError(
        error.description ?? error.code,
        permissionDenied: _isCameraPermissionError(error),
      );
    } on Exception catch (error) {
      _showCameraError(error.toString());
    } finally {
      if (mounted) setState(() => _isTakingPhoto = false);
    }
  }

  Future<void> _chooseFromDevice() async {
    try {
      final image = await widget.onPickFromDevice();
      if (mounted && image != null) Navigator.of(context).pop(image);
    } on Exception catch (error) {
      _showCameraError(error.toString());
    }
  }

  @override
  void dispose() {
    final controller = _controller;
    _controller = null;
    if (controller != null) {
      unawaited(controller.dispose());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final isReady = controller?.value.isInitialized ?? false;

    return Scaffold(
      backgroundColor: Colors.black.inTheme(context, LightColors.onGold),
      appBar: AppBar(
        backgroundColor: Colors.black.inTheme(context, LightColors.onGold),
        foregroundColor: Colors.white.inTheme(context, LightColors.text),
        title: const Text('Take a photo'),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            // On narrow desktop windows, stack the controls instead of
            // forcing both buttons into a Row.
            final isCompact = constraints.maxWidth < 320;

            return Column(
              children: [
                // The preview receives only the space left after the controls.
                // This prevents the camera preview from pushing the controls
                // outside the available height.
                Expanded(
                  child: Center(
                    child: _errorMessage != null
                        ? SingleChildScrollView(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _cameraPermissionDenied
                                      ? 'Camera permission is disabled. Allow camera access for desktop apps in Windows settings.'
                                      : 'Camera unavailable:\n$_errorMessage',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white.inTheme(
                                      context,
                                      LightColors.text,
                                    ),
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                if (_cameraPermissionDenied)
                                  TextButton.icon(
                                    onPressed: _isOpeningSettings
                                        ? null
                                        : _openCameraSettings,
                                    icon: const Icon(Icons.settings_outlined),
                                    label: const Text(
                                      'Open camera privacy settings',
                                      textAlign: TextAlign.center,
                                    ),
                                  )
                                else
                                  ElevatedButton.icon(
                                    onPressed: _isTakingPhoto
                                        ? null
                                        : _initializeCamera,
                                    icon: const Icon(Icons.refresh),
                                    label: const Text('Retry Camera'),
                                  ),
                              ],
                            ),
                          )
                        : isReady && controller != null
                        ? LayoutBuilder(
                            builder: (context, previewConstraints) {
                              return Center(
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxWidth: previewConstraints.maxWidth,
                                    maxHeight: previewConstraints.maxHeight,
                                  ),
                                  child: AspectRatio(
                                    aspectRatio: controller.value.aspectRatio,
                                    child: CameraPreview(controller),
                                  ),
                                ),
                              );
                            },
                          )
                        : const CircularProgressIndicator(),
                  ),
                ),

                // Controls stay inside the available width. On very narrow
                // windows they become vertical; otherwise the button label
                // gets flexible space and can ellipsize safely.
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                  child: isCompact
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextButton.icon(
                              onPressed: _isTakingPhoto
                                  ? null
                                  : _chooseFromDevice,
                              icon: const Icon(Icons.photo_library_outlined),
                              label: const Text(
                                'Choose from device',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Center(
                              child: IconButton.filled(
                                onPressed: isReady && !_isTakingPhoto
                                    ? _takePhoto
                                    : null,
                                icon: _isTakingPhoto
                                    ? SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.black.inTheme(
                                            context,
                                            LightColors.onGold,
                                          ),
                                        ),
                                      )
                                    : const Icon(Icons.camera_alt),
                                iconSize: 26,
                                tooltip: 'Take photo',
                              ),
                            ),
                          ],
                        )
                      : Row(
                          children: [
                            Expanded(
                              child: TextButton.icon(
                                onPressed: _isTakingPhoto
                                    ? null
                                    : _chooseFromDevice,
                                icon: const Icon(Icons.photo_library_outlined),
                                label: const Text(
                                  'Choose from device',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton.filled(
                              onPressed: isReady && !_isTakingPhoto
                                  ? _takePhoto
                                  : null,
                              icon: _isTakingPhoto
                                  ? SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.black.inTheme(
                                          context,
                                          LightColors.onGold,
                                        ),
                                      ),
                                    )
                                  : const Icon(Icons.camera_alt),
                              iconSize: 26,
                              tooltip: 'Take photo',
                            ),
                          ],
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
