import 'package:flutter/material.dart';
import '../../../core/localization/app_strings.dart';
import '../../../data/models/branch_model.dart';
import 'searchable_sheet_field.dart';

Future<BranchModel?> showBranchSearchPicker(
  BuildContext context, {
  required List<BranchModel> branches,
  int? selectedBranchId,
  String? title,
  bool allowAll = false,
}) {
  return showSearchableSheet<BranchModel>(
    context: context,
    title: title ?? AppStrings.t('اختر الفرع', 'Select Branch'),
    items: branches,
    labelBuilder: (b) => b.name,
    subtitleBuilder: (b) => b.code,
    isSelected: (b) => b.id == selectedBranchId,
    itemIcon: Icons.store_outlined,
    searchHint: AppStrings.t('ابحث باسم الفرع أو الرمز...', 'Search branch name or code...'),
    clearOptionValue: allowAll ? BranchModel(id: -1, name: AppStrings.t('جميع الفروع', 'All Branches')) : null,
    clearOptionLabel: allowAll ? AppStrings.t('جميع الفروع', 'All Branches') : null,
  );
}

class BranchSearchField extends StatelessWidget {
  final String label;
  final List<BranchModel> branches;
  final int? selectedBranchId;
  final ValueChanged<BranchModel?> onSelected;
  final String? hint;

  const BranchSearchField({
    super.key,
    required this.label,
    required this.branches,
    required this.selectedBranchId,
    required this.onSelected,
    this.hint,
  });

  @override
  Widget build(BuildContext context) {
    final selected = branches.where((b) => b.id == selectedBranchId).firstOrNull;
    return SearchableSheetField<BranchModel>(
      label: label,
      hint: hint ?? AppStrings.t('اختر الفرع', 'Select Branch'),
      items: branches,
      selectedItem: selected,
      labelBuilder: (b) => b.name,
      subtitleBuilder: (b) => b.code,
      equals: (a, b) => a.id == b.id,
      itemIcon: Icons.store_outlined,
      trailingIcon: Icons.search_rounded,
      searchHint: AppStrings.t('ابحث باسم الفرع أو الرمز...', 'Search branch name or code...'),
      onSelected: onSelected,
    );
  }
}
