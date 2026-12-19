import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../services/catalog_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/equipment_category.dart';
import '../../utils/image_helper.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/status_badge.dart';
import 'registrasi_tiket_page.dart';

/// Katalog perlengkapan milik satu basecamp.
class KatalogPeralatanPage extends StatefulWidget {
  const KatalogPeralatanPage({
    super.key,
    required this.basecamp,
    required this.gunungName,
    this.initialCategory,
  });

  final Map<String, dynamic> basecamp;
  final String gunungName;
  final String? initialCategory;

  @override
  State<KatalogPeralatanPage> createState() => _KatalogPeralatanPageState();
}

class _KatalogPeralatanPageState extends State<KatalogPeralatanPage> {
  final TextEditingController _searchController = TextEditingController();

  List<Map<String, dynamic>> _items = [];
  List<String> _categories = ['Semua'];
  String _selectedCategory = 'Semua';
  String _query = '';
  bool _isLoading = true;

  String get _basecampName =>
      'Basecamp ${widget.basecamp['nama'] ?? 'Unknown'}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load({bool forceRefresh = false}) async {
    setState(() => _isLoading = true);
    final basecampId =
        int.tryParse(widget.basecamp['id']?.toString() ?? '') ?? 0;
    final items = await CatalogService.getPeralatan(
      basecampId,
      forceRefresh: forceRefresh,
    );

    final categories = <String>{'Semua'};
    for (final item in items) {
      final category = item['category']?.toString();
      if (category != null && category.isNotEmpty) categories.add(category);
    }

    if (!mounted) return;
    setState(() {
      _items = items;
      _categories = categories.toList();
      _selectedCategory =
          widget.initialCategory != null &&
              categories.contains(widget.initialCategory)
          ? widget.initialCategory!
          : 'Semua';
      _isLoading = false;
    });
  }

  List<Map<String, dynamic>> get _visibleItems {
    final q = _query.toLowerCase().trim();
    return _items.where((item) {
      final matchCategory =
          _selectedCategory == 'Semua' || item['category'] == _selectedCategory;
      if (!matchCategory) return false;
      if (q.isEmpty) return true;
      final name = item['name']?.toString().toLowerCase() ?? '';
      final desc = item['desc']?.toString().toLowerCase() ?? '';
      return name.contains(q) || desc.contains(q);
    }).toList();
  }

  void _openDetail(Map<String, dynamic> item, bool isDark) {
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 16,
          ),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: AppRadius.xlRadius,
              border: Border.all(color: border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: isDark ? 0.18 : 0.1),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        equipmentCategoryIcon(item['category']?.toString() ?? ''),
                        color: isDark
                            ? const Color(0xFF93C5FD)
                            : AppColors.primary,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item['name']?.toString() ?? 'Peralatan',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$_basecampName â€¢ ${widget.gunungName}',
                            style: TextStyle(
                              fontSize: 12,
                              color: textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if ((item['desc']?.toString() ?? '').isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    item['desc'].toString(),
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _InfoTile(
                        label: 'Harga sewa',
                        value:
                            '${CatalogService.formatRupiah(item['price'])} / hari',
                        isDark: isDark,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _InfoTile(
                        label: 'Stok tersedia',
                        value: '${item['stock'] ?? 0} unit',
                        isDark: isDark,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.darkFieldFill
                        : AppColors.fieldFill,
                    borderRadius: AppRadius.mdRadius,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        LucideIcons.info,
                        size: 16,
                        color: isDark
                            ? AppColors.darkTextMuted
                            : AppColors.textSecondary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Penyewaan alat dilakukan setelah kamu membuat tiket '
                          'pendakian di basecamp ini.',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.4,
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                PrimaryButton(
                  label: 'Pesan tiket di $_basecampName',
                  icon: LucideIcons.ticket,
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    _goToBooking();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _goToBooking() {
    final price = CatalogService.formatRupiah(widget.basecamp['harga_tiket']);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => RegistrasiTiketPage(
          gunungData: {
            'basecamp_id': widget.basecamp['id'],
            'basecamp_nama': _basecampName,
            'nama': widget.gunungName,
            'tarif_weekday': price,
            'tarif_weekend': price,
            'image': widget.basecamp['foto_utama'],
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.background;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        title: const Text('Sewa Alat'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: _isLoading ? null : () => _load(forceRefresh: true),
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        top: false,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  _buildHeader(isDark),
                  _buildSearch(isDark),
                  _buildCategories(isDark),
                  Expanded(child: _buildList(isDark)),
                ],
              ),
      ),
    );
  }

  Widget _buildHeader(bool isDark) {
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 52,
              height: 52,
              child: AppNetworkImage(
                raw: widget.basecamp['foto_utama'],
                fit: BoxFit.cover,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _basecampName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${widget.gunungName} â€¢ ${_items.length} perlengkapan',
                  style: TextStyle(fontSize: 12, color: textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearch(bool isDark) {
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: TextField(
        controller: _searchController,
        onChanged: (value) => setState(() => _query = value),
        style: TextStyle(fontSize: 14, color: textPrimary),
        decoration: InputDecoration(
          hintText: 'Cari perlengkapan...',
          hintStyle: TextStyle(fontSize: 14, color: textSecondary),
          prefixIcon: Icon(LucideIcons.search, size: 19, color: textSecondary),
          suffixIcon: _searchController.text.isEmpty
              ? null
              : IconButton(
                  icon: Icon(LucideIcons.x, size: 18, color: textSecondary),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _query = '');
                  },
                ),
          filled: true,
          fillColor: surface,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
          border: OutlineInputBorder(
            borderRadius: AppRadius.mdRadius,
            borderSide: BorderSide(color: border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: AppRadius.mdRadius,
            borderSide: BorderSide(color: border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: AppRadius.mdRadius,
            borderSide: BorderSide(color: AppColors.primary, width: 1.4),
          ),
        ),
      ),
    );
  }

  Widget _buildCategories(bool isDark) {
    if (_categories.length <= 1) return const SizedBox(height: 12);

    return SizedBox(
      height: 58,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
        itemCount: _categories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final category = _categories[index];
          final selected = category == _selectedCategory;
          return ChoiceChip(
            label: Text(category),
            selected: selected,
            showCheckmark: false,
            onSelected: (value) {
              if (value) setState(() => _selectedCategory = category);
            },
            selectedColor: isDark ? const Color(0xFF5EA2E0) : AppColors.primary,
            backgroundColor: isDark
                ? AppColors.darkFieldFill
                : AppColors.fieldFill,
            side: BorderSide(
              color: selected
                  ? Colors.transparent
                  : (isDark ? AppColors.darkBorder : AppColors.border),
            ),
            labelStyle: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: selected
                  ? (isDark ? const Color(0xFF082033) : Colors.white)
                  : (isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.textSecondary),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          );
        },
      ),
    );
  }

  Widget _buildList(bool isDark) {
    final items = _visibleItems;

    if (items.isEmpty) {
      return _EmptyCatalog(isDark: isDark);
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final item = items[index];
        return _EquipmentCard(
          item: item,
          isDark: isDark,
          onTap: () => _openDetail(item, isDark),
        );
      },
    );
  }
}

class _EquipmentCard extends StatelessWidget {
  const _EquipmentCard({
    required this.item,
    required this.isDark,
    required this.onTap,
  });

  final Map<String, dynamic> item;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.textMuted;
    final image = item['image']?.toString() ?? '';
    final hasImage = image.isNotEmpty && image != 'null';
    final stock = int.tryParse(item['stock']?.toString() ?? '') ?? 0;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.lgRadius,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: AppRadius.lgRadius,
            border: Border.all(color: border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 68,
                  height: 68,
                  child: hasImage
                      ? AppNetworkImage(raw: image, fit: BoxFit.cover)
                      : Container(
                          color: AppColors.primary.withValues(alpha: 
                            isDark ? 0.18 : 0.08,
                          ),
                          child: Icon(
                            equipmentCategoryIcon(item['category']?.toString() ?? ''),
                            color: isDark
                                ? const Color(0xFF93C5FD)
                                : AppColors.primary,
                            size: 28,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item['name']?.toString() ?? 'Peralatan',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item['desc']?.toString() ?? item['category']?.toString() ?? '',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.35,
                        color: textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${CatalogService.formatRupiah(item['price'])} / hari',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? const Color(0xFF7DB5E3)
                                  : AppColors.primary,
                            ),
                          ),
                        ),
                        StatusBadge(
                          label: stock > 0 ? 'Stok $stock' : 'Habis',
                          tone: stock > 0
                              ? BadgeTone.success
                              : BadgeTone.danger,
                          compact: true,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(LucideIcons.chevronRight, size: 18, color: muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.label,
    required this.value,
    required this.isDark,
  });

  final String label;
  final String value;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkFieldFill : AppColors.fieldFill,
        borderRadius: AppRadius.mdRadius,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 11, color: textSecondary)),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyCatalog extends StatelessWidget {
  const _EmptyCatalog({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final textPrimary = isDark
        ? AppColors.darkTextPrimary
        : AppColors.textPrimary;
    final textSecondary = isDark
        ? AppColors.darkTextSecondary
        : AppColors.textSecondary;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: isDark ? 0.18 : 0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(
                LucideIcons.package,
                size: 32,
                color: isDark ? const Color(0xFF93C5FD) : AppColors.primary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Belum ada perlengkapan',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Basecamp ini belum menambahkan alat untuk kategori tersebut.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, height: 1.5, color: textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

