import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_colors.dart';

/// Generic keyboard-aware searchable bottom sheet picker for branches,
/// pickup points, package types, shelves, couriers, etc.
Future<T?> showSearchableSheet<T>({
  required BuildContext context,
  required String title,
  required List<T> items,
  required String Function(T item) labelBuilder,
  String? Function(T item)? subtitleBuilder,
  bool Function(T item)? isSelected,
  IconData itemIcon = Icons.circle_outlined,
  String? searchHint,
  T? clearOptionValue,
  String? clearOptionLabel,
}) {
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      String query = '';
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      return StatefulBuilder(
        builder: (ctx, setSheetState) {
          final q = query.toLowerCase();
          final filtered = items.where((item) {
            if (q.isEmpty) return true;
            final label = labelBuilder(item).toLowerCase();
            final sub = (subtitleBuilder?.call(item) ?? '').toLowerCase();
            return label.contains(q) || sub.contains(q);
          }).toList();

          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: Container(
              height: MediaQuery.of(ctx).size.height * 0.65,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                children: [
                  // Drag handle
                  Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  Text(
                    title,
                    style: GoogleFonts.cairo(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: isDark ? AppColors.darkText : AppColors.lightText,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    style: GoogleFonts.cairo(fontSize: 14),
                    decoration: InputDecoration(
                      hintText: searchHint ?? AppStrings.t('ابحث...', 'Search...'),
                      hintStyle: GoogleFonts.cairo(fontSize: 13),
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    onChanged: (val) => setSheetState(() => query = val.trim()),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(
                            child: Text(
                              AppStrings.t('لا توجد نتائج مطابقة', 'No matching results'),
                              style: GoogleFonts.cairo(
                                color: isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
                              ),
                            ),
                          )
                        : ListView(
                            children: [
                              if (clearOptionLabel != null && clearOptionValue != null) ...[
                                ListTile(
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  leading: const Icon(Icons.all_inclusive_rounded, color: AppColors.primary),
                                  title: Text(
                                    clearOptionLabel,
                                    style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
                                  ),
                                  onTap: () => Navigator.pop(ctx, clearOptionValue),
                                ),
                                const Divider(height: 8),
                              ],
                              ...filtered.map((item) {
                                final selected = isSelected?.call(item) ?? false;
                                final sub = subtitleBuilder?.call(item);
                                return ListTile(
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  selected: selected,
                                  selectedTileColor: AppColors.primary.withValues(alpha: isDark ? 0.16 : 0.08),
                                  leading: Icon(
                                    itemIcon,
                                    size: 20,
                                    color: selected
                                        ? AppColors.primary
                                        : (isDark ? AppColors.darkSubtext : AppColors.lightSubtext),
                                  ),
                                  title: Text(
                                    labelBuilder(item),
                                    style: GoogleFonts.cairo(
                                      fontSize: 14,
                                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: sub != null && sub.isNotEmpty
                                      ? Text(sub, style: GoogleFonts.cairo(fontSize: 11.5))
                                      : null,
                                  trailing: selected
                                      ? const Icon(Icons.check_circle_rounded, color: AppColors.primary, size: 20)
                                      : null,
                                  onTap: () => Navigator.pop(ctx, item),
                                );
                              }),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

class SearchableSheetField<T> extends StatelessWidget {
  final String label;
  final String hint;
  final List<T> items;
  final T? selectedItem;
  final String Function(T item) labelBuilder;
  final String? Function(T item)? subtitleBuilder;
  final bool Function(T a, T b)? equals;
  final ValueChanged<T?> onSelected;
  final IconData itemIcon;
  final IconData trailingIcon;
  final String? searchHint;
  final bool enabled;

  const SearchableSheetField({
    super.key,
    required this.label,
    required this.items,
    required this.selectedItem,
    required this.labelBuilder,
    required this.onSelected,
    this.subtitleBuilder,
    this.equals,
    this.hint = '',
    this.itemIcon = Icons.circle_outlined,
    this.trailingIcon = Icons.search_rounded,
    this.searchHint,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final displayText = selectedItem != null
        ? labelBuilder(selectedItem as T)
        : (hint.isNotEmpty ? hint : label);

    return InkWell(
      onTap: !enabled || items.isEmpty
          ? null
          : () async {
              final picked = await showSearchableSheet<T>(
                context: context,
                title: label,
                items: items,
                labelBuilder: labelBuilder,
                subtitleBuilder: subtitleBuilder,
                isSelected: (item) {
                  if (selectedItem == null) return false;
                  return equals != null
                      ? equals!(item, selectedItem as T)
                      : item == selectedItem;
                },
                itemIcon: itemIcon,
                searchHint: searchHint,
              );
              if (picked != null && context.mounted) {
                onSelected(picked);
              }
            },
      borderRadius: BorderRadius.circular(14),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          labelStyle: GoogleFonts.cairo(fontSize: 13),
          filled: true,
          fillColor: isDark ? AppColors.darkInputFill : AppColors.lightInputFill,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            ),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          suffixIcon: Icon(
            trailingIcon,
            size: 18,
            color: enabled ? AppColors.primary : Colors.grey,
          ),
        ),
        child: Text(
          displayText,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.cairo(
            fontSize: 14,
            fontWeight: selectedItem != null ? FontWeight.w600 : FontWeight.w500,
            color: selectedItem != null
                ? (isDark ? AppColors.darkText : AppColors.lightText)
                : (isDark ? AppColors.darkSubtext : AppColors.lightSubtext),
          ),
        ),
      ),
    );
  }
}
