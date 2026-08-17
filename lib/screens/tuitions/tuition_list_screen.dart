import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/tuition_provider.dart';
import '../../widgets/premium.dart';
import 'tuition_detail_screen.dart';

class TuitionListScreen extends StatefulWidget {
  const TuitionListScreen({super.key});

  @override
  State<TuitionListScreen> createState() => _TuitionListScreenState();
}

class _TuitionListScreenState extends State<TuitionListScreen> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  bool _isLoadingMore = false;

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
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search by tuition code...',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 20),
                            onPressed: () {
                              _searchController.clear();
                              _searchByCode('');
                            },
                          )
                        : null,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                  onSubmitted: _searchByCode,
                  onChanged: (val) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: AppTheme.primaryColor,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: _showFilterSheet,
                  child: const Padding(
                    padding: EdgeInsets.all(10),
                    child: Icon(Icons.filter_list, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ),

        // Active filter chips
        Consumer<TuitionProvider>(
          builder: (_, provider, __) {
            final hasFilters = provider.selectedCity != null ||
                (provider.areaSearch ?? '').isNotEmpty ||
                provider.selectedGender != null;
            if (!hasFilters) return const SizedBox.shrink();
            return Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              color: AppTheme.primaryColor.withOpacity(0.05),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  if (provider.selectedCity != null)
                    Chip(
                      label: Text(
                        provider.selectedCity!,
                        style: const TextStyle(fontSize: 12),
                      ),
                      deleteIcon: const Icon(Icons.close, size: 16),
                      onDeleted: () {
                        provider.setFilters(
                          area: provider.areaSearch,
                          gender: provider.selectedGender,
                        );
                        provider.loadTuitions(refresh: true);
                      },
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                    ),
                  if ((provider.areaSearch ?? '').isNotEmpty)
                    Chip(
                      label: Text(
                        provider.areaSearch!,
                        style: const TextStyle(fontSize: 12),
                      ),
                      deleteIcon: const Icon(Icons.close, size: 16),
                      onDeleted: () {
                        provider.setFilters(
                          city: provider.selectedCity,
                          gender: provider.selectedGender,
                        );
                        provider.loadTuitions(refresh: true);
                      },
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                    ),
                  if (provider.selectedGender != null)
                    Chip(
                      label: Text(
                        provider.selectedGender!,
                        style: const TextStyle(fontSize: 12),
                      ),
                      deleteIcon: const Icon(Icons.close, size: 16),
                      onDeleted: () {
                        provider.setFilters(
                          city: provider.selectedCity,
                          area: provider.areaSearch,
                        );
                        provider.loadTuitions(refresh: true);
                      },
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            );
          },
        ),

        // Tuition list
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
                      provider.clearFilters();
                      provider.loadTuitions(refresh: true);
                    },
                    child: const Text('Clear filters'),
                  ),
                );
              }

              return RefreshIndicator(
                onRefresh: () => provider.loadTuitions(refresh: true),
                child: ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(12),
                  itemCount:
                      provider.tuitions.length + (_isLoadingMore ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index == provider.tuitions.length) {
                      return const Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }

                    final tuition = provider.tuitions[index];
                    return _TuitionCard(
                      tuition: tuition,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => TuitionDetailScreen(
                              tuitionId: tuition['id'],
                            ),
                          ),
                        );
                      },
                      // Allow applying by default; only block when the backend
                      // explicitly says not eligible or already applied.
                      onApply: (tuition['can_apply'] != false &&
                              tuition['has_applied'] != true)
                          ? () => _showApplyDialog(tuition['id'])
                          : null,
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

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
  final VoidCallback? onApply;

  const _TuitionCard({
    required this.tuition,
    required this.onTap,
    this.onApply,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final code = (tuition['tuition_code'] ?? '').toString();
    final area = (tuition['area'] ?? '').toString();
    final city = (tuition['city'] ?? '').toString();
    final location = [area, city].where((s) => s.isNotEmpty).join(', ');
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header row: code + salary.
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (code.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppTheme.sageSoft,
                        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                      ),
                      child: Text(
                        code,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppTheme.forest,
                          fontSize: 12.5,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  Text(
                    '৳${tuition['salary'] ?? '0'}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                      letterSpacing: -0.3,
                      color: AppTheme.forest,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Location
              if (location.isNotEmpty)
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined,
                        size: 16, color: AppTheme.slate),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        location,
                        style: textTheme.bodyMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 10),

              // Details row
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _DetailChip(icon: Icons.class_outlined, text: tuition['class'] ?? ''),
                  _DetailChip(icon: Icons.language_rounded, text: tuition['medium'] ?? ''),
                  _DetailChip(icon: Icons.person_outline, text: tuition['prefered_gender'] ?? ''),
                  _DetailChip(
                    icon: Icons.calendar_today_rounded,
                    text: (tuition['day_per_week'] ?? '')
                            .toString()
                            .trim()
                            .isEmpty
                        ? ''
                        : '${tuition['day_per_week']} days/wk',
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Apply button / applied state.
              if (tuition['has_applied'] == true)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: AppTheme.successColor.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.check_circle_rounded,
                          size: 17, color: AppTheme.successColor),
                      SizedBox(width: 6),
                      Text(
                        'Already Applied',
                        style: TextStyle(
                          color: AppTheme.successColor,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                )
              else if (onApply != null)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: onApply,
                    icon: const Icon(Icons.send_rounded, size: 18),
                    label: const Text('Apply Now'),
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(0, 46),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailChip extends StatelessWidget {
  final IconData icon;
  final String text;

  const _DetailChip({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    if (text.trim().isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: AppTheme.mist,
        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppTheme.slate),
          const SizedBox(width: 5),
          Text(
            text,
            style: const TextStyle(
                fontSize: 12, color: AppTheme.ink, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}
