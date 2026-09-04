import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../config/theme.dart';
import '../../providers/tuition_provider.dart';
import '../../providers/favorites_provider.dart';
import '../../utils/bd_geo.dart';
import '../../widgets/premium.dart';
import 'tuition_detail_screen.dart';

/// Client-side ordering for the loaded tuition list.
enum _SortMode { latest, salaryHigh, salaryLow }

class TuitionListScreen extends StatefulWidget {
  const TuitionListScreen({super.key});

  @override
  State<TuitionListScreen> createState() => _TuitionListScreenState();
}

class _TuitionListScreenState extends State<TuitionListScreen> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  bool _isLoadingMore = false;

  // View + client-side refinements for the redesigned list.
  bool _mapView = false;
  bool _showTrustBanner = true;
  _SortMode _sortMode = _SortMode.latest;
  String? _mediumFilter; // client-side: 'Bangla', 'English', or null (all)

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = Provider.of<TuitionProvider>(context, listen: false);
      provider.loadTuitions(refresh: true);
      provider.loadCities();
    });
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      _loadMore();
    }
  }

  Future<void> _loadMore() async {
    if (_isLoadingMore) return;
    final provider = Provider.of<TuitionProvider>(context, listen: false);
    if (provider.currentPage >= provider.lastPage) return;

    setState(() => _isLoadingMore = true);
    await provider.loadNextPage();
    setState(() => _isLoadingMore = false);
  }

  void _showFilterSheet() {
    final provider = Provider.of<TuitionProvider>(context, listen: false);
    String? tempCity = provider.selectedCity;
    String? tempGender = provider.selectedGender;
    final areaController =
        TextEditingController(text: provider.areaSearch ?? '');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return DraggableScrollableSheet(
              initialChildSize: 0.6,
              minChildSize: 0.4,
              maxChildSize: 0.85,
              expand: false,
              builder: (_, scrollController) {
                return Padding(
                  padding: const EdgeInsets.all(20),
                  child: ListView(
                    controller: scrollController,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Filter Tuitions',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              setModalState(() {
                                tempCity = null;
                                areaController.clear();
                                tempGender = null;
                              });
                            },
                            child: const Text('Clear All'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // City selection
                      const Text(
                        'City',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Consumer<TuitionProvider>(
                        builder: (_, tp, __) => Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: tp.cities.map((city) {
                            final selected = tempCity == city;
                            return FilterChip(
                              label: Text(city),
                              selected: selected,
                              selectedColor:
                                  AppTheme.primaryColor.withOpacity(0.2),
                              checkmarkColor: AppTheme.primaryColor,
                              onSelected: (val) {
                                setModalState(() {
                                  tempCity = val ? city : null;
                                });
                              },
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Area / Address search (free-text). Mirrors the website's
                      // "Tuition Address" field: type any part of the area or
                      // address (e.g. "badda") and the backend LIKE-searches it,
                      // so every dirty label variant is matched instead of
                      // needing an exact pick.
                      const Text(
                        'Area / Address',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: areaController,
                        textInputAction: TextInputAction.search,
                        decoration: const InputDecoration(
                          hintText: 'e.g. Badda, Uttara, Rampura…',
                          prefixIcon:
                              Icon(Icons.location_on_outlined, size: 20),
                          isDense: true,
                          border: OutlineInputBorder(),
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Gender filter
                      const Text(
                        'Preferred Gender',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: ['Male', 'Female', 'Any'].map((g) {
                          // "Any" means no gender filter (null). Show it as
                          // selected whenever no specific gender is chosen, and
                          // never send 'Any' to the backend — it can't match it.
                          final isAny = g == 'Any';
                          final selected =
                              isAny ? tempGender == null : tempGender == g;
                          return ChoiceChip(
                            label: Text(g),
                            selected: selected,
                            selectedColor:
                                AppTheme.primaryColor.withOpacity(0.2),
                            onSelected: (val) {
                              setModalState(() {
                                tempGender = isAny ? null : (val ? g : null);
                              });
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 24),

                      // Apply button
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () {
                            provider.setFilters(
                              city: tempCity,
                              area: areaController.text,
                              gender: tempGender,
                            );
                            provider.loadTuitions(refresh: true);
                            Navigator.pop(ctx);
                          },
                          child: const Text('Apply Filters'),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    ).whenComplete(() => areaController.dispose());
  }

  void _searchByCode(String code) {
    final provider = Provider.of<TuitionProvider>(context, listen: false);
    provider.setFilters(
      city: provider.selectedCity,
      area: provider.areaSearch,
      gender: provider.selectedGender,
      code: code.isNotEmpty ? code : null,
    );
    provider.loadTuitions(refresh: true);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Search bar and filter
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search by tuition code...',
                    prefixIcon: const Icon(Icons.search, size: 18),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              _searchByCode('');
                            },
                          )
                        : null,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                  ),
                  style: const TextStyle(fontSize: 13),
                  onSubmitted: _searchByCode,
                  onChanged: (val) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: AppTheme.primaryColor,
                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                  onTap: _showFilterSheet,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.tune_rounded, color: Colors.white, size: 16),
                        SizedBox(width: 5),
                        Text('Filter',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 12.5)),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        // Filter chips + result count + List/Map toggle.
        _buildToolbar(),

        // Body: list or map view.
        Expanded(
          child: Consumer<TuitionProvider>(
            builder: (context, provider, _) {
              if (provider.isLoading && provider.tuitions.isEmpty) {
                return const Center(child: CircularProgressIndicator());
              }

              if (provider.error != null && provider.tuitions.isEmpty) {
                return ErrorStateView(
                  message: provider.error!,
                  onRetry: () => provider.loadTuitions(refresh: true),
                );
              }

              if (provider.tuitions.isEmpty) {
                return EmptyState(
                  icon: Icons.search_off_rounded,
                  title: 'No tuitions found',
                  message:
                      'Try widening your filters or clearing them to see everything available.',
                  action: OutlinedButton(
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _mediumFilter = null);
                      provider.clearFilters();
                      provider.loadTuitions(refresh: true);
                    },
                    child: const Text('Clear filters'),
                  ),
                );
              }

              final items = _visibleTuitions(provider.tuitions);
              return _mapView
                  ? _buildMapBody(items)
                  : _buildListBody(provider, items);
            },
          ),
        ),

        // "Verified & Trusted Tutors" banner (dismissible).
        if (_showTrustBanner) _buildTrustBanner(),
      ],
    );
  }

  /// Apply client-side medium filter + sort to the loaded tuitions.
  List<dynamic> _visibleTuitions(List<dynamic> source) {
    Iterable<dynamic> items = source;

    if (_mediumFilter != null) {
      final needle = _mediumFilter!.toLowerCase();
      items = items.where((t) =>
          (t['medium'] ?? '').toString().toLowerCase().contains(needle));
    }

    final list = items.toList();
    int salary(dynamic t) {
      final digits =
          (t['salary'] ?? '').toString().replaceAll(RegExp(r'[^0-9]'), '');
      return int.tryParse(digits) ?? 0;
    }

    switch (_sortMode) {
      case _SortMode.salaryHigh:
        list.sort((a, b) => salary(b).compareTo(salary(a)));
        break;
      case _SortMode.salaryLow:
        list.sort((a, b) => salary(a).compareTo(salary(b)));
        break;
      case _SortMode.latest:
        break;
    }
    return list;
  }

  Widget _buildListBody(TuitionProvider provider, List<dynamic> items) {
    return RefreshIndicator(
      onRefresh: () => provider.loadTuitions(refresh: true),
      child: ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        itemCount: items.length + (_isLoadingMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == items.length) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            );
          }

          final tuition = items[index];
          return _TuitionCard(
            tuition: tuition,
            onTap: () => _openDetails(tuition['id']),
          );
        },
      ),
    );
  }

  void _openDetails(dynamic id) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => TuitionDetailScreen(tuitionId: id)),
    );
  }

  // --- Toolbar: filter chips + count + List/Map toggle -------------------

  Widget _buildToolbar() {
    return Consumer<TuitionProvider>(
      builder: (context, provider, _) {
        final sortLabel = switch (_sortMode) {
          _SortMode.latest => 'Latest',
          _SortMode.salaryHigh => 'Salary: High',
          _SortMode.salaryLow => 'Salary: Low',
        };
        return Container(
          color: Colors.white,
          padding: const EdgeInsets.only(bottom: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    _pill(
                      icon: Icons.swap_vert_rounded,
                      label: 'Sort: $sortLabel',
                      active: _sortMode != _SortMode.latest,
                      onTap: _openSortMenu,
                    ),
                    const SizedBox(width: 6),
                    _pill(
                      icon: Icons.place_outlined,
                      label: (provider.areaSearch?.isNotEmpty ?? false)
                          ? provider.areaSearch!
                          : 'Area',
                      active: provider.areaSearch?.isNotEmpty ?? false,
                      onTap: _openAreaDialog,
                    ),
                    const SizedBox(width: 6),
                    _pill(
                      icon: Icons.menu_book_rounded,
                      label: _mediumFilter ?? 'Medium',
                      active: _mediumFilter != null,
                      onTap: _openMediumMenu,
                    ),
                    const SizedBox(width: 6),
                    _pill(
                      icon: Icons.person_outline_rounded,
                      label: provider.selectedGender ?? 'Gender',
                      active: provider.selectedGender != null,
                      onTap: _openGenderMenu,
                    ),
                    const SizedBox(width: 6),
                    _pill(
                      icon: Icons.tune_rounded,
                      label: 'More',
                      active: provider.selectedCity != null,
                      onTap: _showFilterSheet,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    Text(
                      '${provider.total}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                        color: AppTheme.forest,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Text(
                      'Tuition Found',
                      style: TextStyle(color: AppTheme.muted, fontSize: 12),
                    ),
                    const Spacer(),
                    _viewToggle(),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _pill({
    required IconData icon,
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    final fg = active ? AppTheme.forest : AppTheme.slate;
    return Material(
      color: active ? AppTheme.sageSoft : Colors.white,
      borderRadius: BorderRadius.circular(AppTheme.radiusMd),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            border: Border.all(
              color: active ? AppTheme.forest.withOpacity(0.35) : AppTheme.line,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: fg),
              const SizedBox(width: 5),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 110),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: fg,
                    fontWeight: FontWeight.w600,
                    fontSize: 11.5,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              Icon(Icons.keyboard_arrow_down_rounded, size: 14, color: fg),
            ],
          ),
        ),
      ),
    );
  }

  Widget _viewToggle() {
    Widget seg(String label, IconData icon, bool selected, VoidCallback onTap) {
      return InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(AppTheme.radiusSm),
            boxShadow: selected ? AppTheme.softShadow : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon,
                  size: 13,
                  color: selected ? AppTheme.forest : AppTheme.muted),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: selected ? AppTheme.forest : AppTheme.muted,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppTheme.mist,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
      ),
      child: Row(
        children: [
          seg('List', Icons.view_agenda_outlined, !_mapView,
              () => setState(() => _mapView = false)),
          seg('Map', Icons.map_outlined, _mapView,
              () => setState(() => _mapView = true)),
        ],
      ),
    );
  }

  // --- Chip menus --------------------------------------------------------

  Future<void> _pickOption({
    required String title,
    required List<String> options,
    required String? current,
    required ValueChanged<String> onSelected,
  }) async {
    await showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Eyebrow(title),
            ),
            ...options.map((o) {
              final selected = o == current;
              return ListTile(
                title: Text(o,
                    style: TextStyle(
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                        color: selected ? AppTheme.forest : AppTheme.ink)),
                trailing: selected
                    ? const Icon(Icons.check_rounded, color: AppTheme.forest)
                    : null,
                onTap: () {
                  Navigator.pop(ctx);
                  onSelected(o);
                },
              );
            }),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _openSortMenu() {
    final labels = {
      'Latest': _SortMode.latest,
      'Salary: High to Low': _SortMode.salaryHigh,
      'Salary: Low to High': _SortMode.salaryLow,
    };
    final current =
        labels.entries.firstWhere((e) => e.value == _sortMode).key;
    _pickOption(
      title: 'Sort by',
      options: labels.keys.toList(),
      current: current,
      onSelected: (v) => setState(() => _sortMode = labels[v]!),
    );
  }

  void _openMediumMenu() {
    _pickOption(
      title: 'Medium',
      options: const ['All', 'Bangla', 'English'],
      current: _mediumFilter ?? 'All',
      onSelected: (v) =>
          setState(() => _mediumFilter = v == 'All' ? null : v),
    );
  }

  void _openGenderMenu() {
    final provider = Provider.of<TuitionProvider>(context, listen: false);
    _pickOption(
      title: 'Preferred gender',
      options: const ['Any', 'Male', 'Female'],
      current: provider.selectedGender ?? 'Any',
      onSelected: (v) {
        provider.setFilters(
          city: provider.selectedCity,
          area: provider.areaSearch,
          gender: v == 'Any' ? null : v,
          code: null,
        );
        provider.loadTuitions(refresh: true);
      },
    );
  }

  void _openAreaDialog() {
    final provider = Provider.of<TuitionProvider>(context, listen: false);
    final controller =
        TextEditingController(text: provider.areaSearch ?? '');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Search by area'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            hintText: 'e.g. Badda, Uttara, Rampura…',
            prefixIcon: Icon(Icons.location_on_outlined),
          ),
          onSubmitted: (_) => Navigator.pop(ctx, true),
        ),
        actions: [
          if ((provider.areaSearch ?? '').isNotEmpty)
            TextButton(
              onPressed: () {
                controller.clear();
                Navigator.pop(ctx, true);
              },
              child: const Text('Clear'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Search'),
          ),
        ],
      ),
    ).then((ok) {
      if (ok == true) {
        provider.setFilters(
          city: provider.selectedCity,
          area: controller.text.trim(),
          gender: provider.selectedGender,
          code: null,
        );
        provider.loadTuitions(refresh: true);
      }
      controller.dispose();
    });
  }

  // --- Map view ----------------------------------------------------------

  Widget _buildMapBody(List<dynamic> items) {
    final markers = <Marker>[];
    LatLng? first;
    for (final t in items) {
      final id = (t['id'] is int)
          ? t['id'] as int
          : int.tryParse('${t['id']}') ?? 0;
      final point = BdGeo.resolve(
        address: (t['tuition_address'] ?? t['address'])?.toString(),
        area: t['area']?.toString(),
        city: t['city']?.toString(),
        seed: id,
      );
      first ??= point;
      markers.add(
        Marker(
          point: point,
          width: 44,
          height: 44,
          child: GestureDetector(
            onTap: () => _showMapPreview(t),
            child: const Icon(Icons.location_on,
                color: AppTheme.forest, size: 40),
          ),
        ),
      );
    }

    return Stack(
      children: [
        FlutterMap(
          options: MapOptions(
            initialCenter: first ?? BdGeo.fallback,
            initialZoom: 11.5,
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.bdtuition.app',
            ),
            MarkerLayer(markers: markers),
          ],
        ),
        // Honest note: pins are neighborhood-level approximations.
        Positioned(
          left: 12,
          right: 12,
          bottom: 12,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.92),
              borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              boxShadow: AppTheme.softShadow,
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline_rounded,
                    size: 15, color: AppTheme.muted),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Pins show the area/zone, not the exact address.',
                    style: TextStyle(fontSize: 11.5, color: AppTheme.muted),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _showMapPreview(Map<String, dynamic> t) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final req = (t['tutor_requirement'] ?? 'Tuition').toString();
        final loc = [t['area'], t['city']]
            .where((s) => (s ?? '').toString().isNotEmpty)
            .join(', ');
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(req,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        color: AppTheme.forest)),
                const SizedBox(height: 6),
                Row(children: [
                  const Icon(Icons.location_on_outlined,
                      size: 15, color: AppTheme.slate),
                  const SizedBox(width: 4),
                  Expanded(
                      child: Text(loc,
                          style: const TextStyle(color: AppTheme.slate))),
                ]),
                const SizedBox(height: 6),
                Text('৳${t['salary'] ?? '0'} / month',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                        color: AppTheme.forest)),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _openDetails(t['id']);
                    },
                    icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                    label: const Text('View Details'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // --- Trust banner ------------------------------------------------------

  Widget _buildTrustBanner() {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.sageSoft,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: const BoxDecoration(
              color: AppTheme.forest,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.verified_user_rounded,
                color: Colors.white, size: 18),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Verified & Trusted Tutors',
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                        color: AppTheme.forest)),
                SizedBox(height: 2),
                Text('All tutors are verified. Your safety is our priority.',
                    style: TextStyle(fontSize: 11.5, color: AppTheme.slate)),
              ],
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close_rounded,
                size: 18, color: AppTheme.muted),
            onPressed: () => setState(() => _showTrustBanner = false),
          ),
        ],
      ),
    );
  }

  // ignore: unused_element
  void _showApplyDialog(int tuitionId) {
    final referenceController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Apply for Tuition'),
        content: TextField(
          controller: referenceController,
          decoration: const InputDecoration(
            labelText: 'Authority Reference',
            hintText: 'Enter your reference (optional)',
          ),
          maxLines: 2,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final provider =
                  Provider.of<TuitionProvider>(context, listen: false);
              final result = await provider.applyForTuition(
                tuitionId,
                referenceController.text.trim(),
              );
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    result['message'] ?? (result['success'] == true
                        ? 'Applied successfully!'
                        : 'Failed to apply'),
                  ),
                  backgroundColor: result['success'] == true
                      ? AppTheme.successColor
                      : AppTheme.errorColor,
                ),
              );
              if (result['success'] == true) {
                provider.loadTuitions(refresh: true);
              }
            },
            child: const Text('Apply'),
          ),
        ],
      ),
    );
  }
}

class _TuitionCard extends StatelessWidget {
  final Map<String, dynamic> tuition;
  final VoidCallback onTap;

  const _TuitionCard({
    required this.tuition,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final id = (tuition['id'] is int)
        ? tuition['id'] as int
        : int.tryParse('${tuition['id']}') ?? 0;
    final gt = _GenderTheme.of(
        _pick(['prefered_gender', 'preferred_gender', 'gender']));
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _avatar(gt),
                      const SizedBox(width: 10),
                      Expanded(child: _middle(gt)),
                      const SizedBox(width: 8),
                      _rightColumn(context, gt, id),
                    ],
                  ),
                  _chipsRow(gt),
                ],
              ),
            ),
            _footer(gt),
          ],
        ),
      ),
    );
  }

  /// "12000" → "12,000". Leaves ranges/non-numeric text untouched.
  String _money(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty || digits.length != raw.trim().length) return raw;
    final b = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) b.write(',');
      b.write(digits[i]);
    }
    return b.toString();
  }

  /// "bangla medium" → "Bangla Medium" (chip labels read as proper nouns).
  String _titleCase(String raw) => raw
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .map((w) => w.length == 1
          ? w.toUpperCase()
          : w[0].toUpperCase() + w.substring(1).toLowerCase())
      .join(' ');

  /// Reads the first non-empty value among several possible API keys.
  String _pick(List<String> keys) {
    for (final k in keys) {
      final v = tuition[k];
      if (v != null && v.toString().trim().isNotEmpty) {
        return v.toString().trim();
      }
    }
    return '';
  }

  /// Gender-tinted portrait avatar with a "New" badge for recent posts.
  Widget _avatar(_GenderTheme gt) {
    final tile = Container(
      width: 56,
      height: 62,
      decoration: BoxDecoration(
        color: gt.soft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(gt.avatar, color: gt.primary, size: 34),
    );
    if (!_isNew(tuition)) return tile;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        tile,
        Positioned(
          top: -6,
          left: -4,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: gt.primary,
              borderRadius: BorderRadius.circular(20),
              boxShadow: AppTheme.softShadow,
            ),
            child: const Text('New',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 8.5,
                    fontWeight: FontWeight.w700)),
          ),
        ),
      ],
    );
  }

  Widget _middle(_GenderTheme gt) {
    final requirement = _pick([
      'tutor_requirement',
      'tutor_requirements',
      'other_requirements',
      'requirements'
    ]);
    final addressDetail = _pick(['tuition_address', 'address', 'full_address']);
    final area = (tuition['area'] ?? '').toString().trim();
    final city = (tuition['city'] ?? '').toString().trim();
    final location = [area, city].where((s) => s.isNotEmpty).join(', ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (requirement.isNotEmpty)
          Text(
            requirement,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: AppTheme.ink,
              fontSize: 13,
              height: 1.22,
              letterSpacing: -0.1,
            ),
          ),
        if (addressDetail.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            addressDetail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppTheme.slate, fontSize: 10.5),
          ),
        ],
        if (location.isNotEmpty) ...[
          const SizedBox(height: 5),
          Row(
            children: [
              const Icon(Icons.location_on_outlined,
                  size: 12, color: AppTheme.slate),
              const SizedBox(width: 2),
              Expanded(
                child: Text(
                  location,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: AppTheme.slate,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  /// Class / Medium / Gender chips laid out full-width on a single line
  /// (directly below the avatar+info+price row) so they never crowd the
  /// title column. Extra chips scroll horizontally instead of wrapping.
  Widget _chipsRow(_GenderTheme gt) {
    final rawClass = _pick(['class', 'student_class']);
    final rawMedium = _pick(['medium', 'version']);
    // Bare "11" reads as noise next to the other chips — label it.
    final klass = rawClass.isEmpty
        ? ''
        : (RegExp(r'class', caseSensitive: false).hasMatch(rawClass)
            ? rawClass
            : 'Class $rawClass');
    final medium = rawMedium.isEmpty ? '' : _titleCase(rawMedium);
    final chips = <Widget>[
      if (klass.isNotEmpty)
        _DetailChip(
            icon: Icons.menu_book_rounded, text: klass, accent: gt.primary),
      if (medium.isNotEmpty)
        _DetailChip(
            icon: Icons.language_rounded, text: medium, accent: gt.primary),
      if (gt.label != null)
        _DetailChip(
            icon: gt.genderIcon, text: gt.label!, accent: gt.primary),
    ];
    if (chips.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 9),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: Row(
          children: [
            for (int i = 0; i < chips.length; i++) ...[
              if (i > 0) const SizedBox(width: 5),
              chips[i],
            ],
          ],
        ),
      ),
    );
  }

  Widget _rightColumn(BuildContext context, _GenderTheme gt, int id) {
    final applied = tuition['has_applied'] == true;
    final salary = _pick(['salary', 'salary_amount', 'salary_range']);
    return SizedBox(
      width: 86,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              '৳${salary.isEmpty ? '0' : _money(salary)}',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16.5,
                letterSpacing: -0.4,
                color: gt.primary,
              ),
            ),
          ),
          const Text(
            '/ month',
            textAlign: TextAlign.right,
            style: TextStyle(color: AppTheme.muted, fontSize: 9.5),
          ),
          const SizedBox(height: 7),
          if (applied)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 5),
              decoration: BoxDecoration(
                color: AppTheme.successColor.withOpacity(0.10),
                borderRadius: BorderRadius.circular(7),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_circle_rounded,
                      size: 12, color: AppTheme.successColor),
                  SizedBox(width: 3),
                  Text('Applied',
                      style: TextStyle(
                          color: AppTheme.successColor,
                          fontWeight: FontWeight.w700,
                          fontSize: 10.5)),
                ],
              ),
            )
          else
            ElevatedButton(
              onPressed: onTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: gt.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 28),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(7)),
                textStyle: const TextStyle(
                    fontSize: 10.5, fontWeight: FontWeight.w700),
              ),
              child: const Text('View Details',
                  maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          const SizedBox(height: 4),
          _FavoriteButton(id: id, accent: gt.primary),
        ],
      ),
    );
  }

  /// Full-width tinted footer: time to teach, duration, days per week.
  Widget _footer(_GenderTheme gt) {
    final time = _pick([
      'time',
      'preferred_time',
      'prefered_time',
      'tuition_time',
      'tution_time',
      'class_time'
    ]);
    final duration = _pick([
      'duration',
      'class_duration',
      'prefered_duration',
      'preferred_duration'
    ]);
    final rawDays = _pick(['day_per_week', 'days_per_week', 'day', 'days']);
    final days = rawDays.isEmpty
        ? ''
        : (RegExp(r'day', caseSensitive: false).hasMatch(rawDays)
            ? rawDays
            : '$rawDays Days');

    if (time.isEmpty && duration.isEmpty && days.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: gt.footer,
        border: Border(
            top: BorderSide(color: gt.primary.withOpacity(0.12))),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _footerCell(gt, Icons.access_time_rounded, 'Time to Teach', time,
              flex: 5),
          _footerDivider(gt),
          _footerCell(
              gt, Icons.hourglass_bottom_rounded, 'Duration', duration,
              flex: 4),
          _footerDivider(gt),
          _footerCell(gt, Icons.calendar_today_rounded, 'Days/Week', days,
              flex: 4),
        ],
      ),
    );
  }

  Widget _footerDivider(_GenderTheme gt) => Container(
        width: 1,
        height: 20,
        margin: const EdgeInsets.symmetric(horizontal: 6),
        color: gt.primary.withOpacity(0.14),
      );

  /// One footer stat rendered inline as "Label: value" (mockup style) so the
  /// strip stays a single low band instead of a two-line block.
  Widget _footerCell(
      _GenderTheme gt, IconData icon, String label, String value,
      {int flex = 1}) {
    return Expanded(
      flex: flex,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, size: 11, color: gt.primary),
          const SizedBox(width: 3),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$label: ',
                    style: TextStyle(
                      color: gt.primary,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  TextSpan(
                    text: value.isEmpty ? '—' : value,
                    style: const TextStyle(
                      color: AppTheme.ink,
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(height: 1.2),
            ),
          ),
        ],
      ),
    );
  }

  /// A tuition counts as "new" when created within the last 7 days, or when
  /// the backend explicitly flags it. Unknown/unparseable dates → not new.
  bool _isNew(Map<String, dynamic> t) {
    if (t['is_new'] == true || t['new'] == true) return true;
    final raw = (t['created_at'] ?? '').toString();
    if (raw.isEmpty) return false;
    final dt = DateTime.tryParse(raw);
    if (dt == null) return false;
    return DateTime.now().difference(dt).inDays <= 7;
  }
}
/// Resolves the accent palette + avatar glyph for a tuition's preferred
/// tutor gender. Female → rose, Male → blue, unknown → brand forest.
class _GenderTheme {
  final Color primary; // strong accent (price, button, chips)
  final Color soft; // avatar tile background
  final Color footer; // footer bar background
  final IconData avatar; // large portrait glyph
  final IconData genderIcon; // small chip glyph
  final String? label; // 'Female' / 'Male' / null

  const _GenderTheme(
    this.primary,
    this.soft,
    this.footer,
    this.avatar,
    this.genderIcon,
    this.label,
  );

  static _GenderTheme of(String raw) {
    final g = raw.trim().toLowerCase();
    if (g.contains('female') || g == 'f') {
      return const _GenderTheme(
        Color(0xFFD81B60),
        Color(0xFFFCE4EC),
        Color(0xFFFDF1F6),
        Icons.face_3_rounded,
        Icons.female_rounded,
        'Female',
      );
    }
    if (g.contains('male') || g == 'm') {
      return const _GenderTheme(
        Color(0xFF1565C0),
        Color(0xFFE3F2FD),
        Color(0xFFEFF6FE),
        Icons.face_rounded,
        Icons.male_rounded,
        'Male',
      );
    }
    return const _GenderTheme(
      AppTheme.forest,
      AppTheme.sageSoft,
      Color(0xFFF1F6F2),
      Icons.person_rounded,
      Icons.people_alt_rounded,
      null,
    );
  }
}

class _DetailChip extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color accent;

  const _DetailChip({
    required this.icon,
    required this.text,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    if (text.trim().isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: accent.withOpacity(0.06),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: accent.withOpacity(0.30)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: accent),
          const SizedBox(width: 3),
          Text(
            text,
            style: TextStyle(
                fontSize: 10, color: accent, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

/// Heart button that reflects and toggles the device-local favorite state.
class _FavoriteButton extends StatelessWidget {
  final int id;
  final Color accent;
  const _FavoriteButton({required this.id, required this.accent});

  @override
  Widget build(BuildContext context) {
    return Consumer<FavoritesProvider>(
      builder: (context, favs, _) {
        final isFav = favs.isFavorite(id);
        return Center(
          child: InkWell(
            borderRadius: BorderRadius.circular(30),
            onTap: () async {
              final nowFav = await favs.toggle(id);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    duration: const Duration(milliseconds: 900),
                    content: Text(nowFav
                        ? 'Saved to favorites'
                        : 'Removed from favorites'),
                  ),
                );
              }
            },
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isFav ? accent.withOpacity(0.10) : Colors.transparent,
                border: Border.all(
                  color: isFav ? accent.withOpacity(0.55) : AppTheme.line,
                ),
              ),
              child: Icon(
                isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                size: 14,
                color: isFav ? accent : AppTheme.muted,
              ),
            ),
          ),
        );
      },
    );
  }
}

