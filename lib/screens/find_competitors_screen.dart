import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../utils/wire.dart';
import '../widgets/neu_widgets.dart';
import '../widgets/upgrade_prompt.dart';
import 'plan_screen.dart';
import '../app_nav.dart';

/// Finds nearby businesses in the same category and adds them as competitors.
///
/// The app could previously only read the competitor list, so an owner opening
/// Visibility saw an empty leaderboard telling them to go and use the website.
/// The API has had discovery and bulk-add all along; this is the missing half.
class FindCompetitorsScreen extends StatefulWidget {
  const FindCompetitorsScreen({super.key});

  @override
  State<FindCompetitorsScreen> createState() => _FindCompetitorsScreenState();
}

class _FindCompetitorsScreenState extends State<FindCompetitorsScreen> {
  List<dynamic> _suggestions = [];
  final Set<String> _picked = {};
  bool _loading = true;
  bool _saving = false;
  String? _error;
  bool _locked = false;

  static String _keyOf(dynamic s) =>
      s['place_id'] as String? ?? s['name'] as String;

  @override
  void initState() {
    super.initState();
    _discover();
  }

  Future<void> _discover() async {
    final loc = context.read<AppProvider>().selectedLocation;
    if (loc == null) {
      setState(() {
        _loading = false;
        _error = 'Choose a business first.';
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      _suggestions = await ApiService.discoverCompetitors(loc['id'] as String);
    } on ApiException catch (e) {
      _locked = e.needsUpgrade;
      if (!e.needsUpgrade) _error = e.message;
    } catch (e) {
      _error = e.toString().replaceAll('Exception: ', '');
    }

    if (mounted) setState(() => _loading = false);
  }

  Future<void> _add() async {
    final loc = context.read<AppProvider>().selectedLocation;
    if (loc == null || _picked.isEmpty) return;

    setState(() => _saving = true);

    final chosen = _suggestions
        .where(
          (s) =>
              _picked.contains(s['place_id'] as String? ?? s['name'] as String),
        )
        .map(
          (s) => {
            'name': s['name'],
            'place_id': s['place_id'],
            'rating': s['rating'],
            'review_count': s['review_count'],
          },
        )
        .toList();

    try {
      await ApiService.bulkAddCompetitors(loc['id'] as String, chosen);
      if (mounted) Navigator.pop(context, true);
      return;
    } catch (e) {
      // Deliberately not the same _error field _discover() uses - that one
      // drives the whole-screen error branch below, which would replace the
      // picker (and the selections still held in _picked) with a "Try
      // again" that re-runs discovery instead of just retrying the save.
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
        );
      }
    }

    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final loc = context.watch<AppProvider>().selectedLocation;

    return NeuScaffold(
      scrollable: false,
      bottomNav: persistentBottomNav(context, currentIndex: 2),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: NeuCard(
                padding: const EdgeInsets.all(10),
                borderRadius: 13,
                child: const Icon(
                  Icons.arrow_back_ios_rounded,
                  size: 18,
                  color: AppColors.textMuted,
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Find competitors',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              loc != null
                  ? 'Businesses like ${loc['store_name']} nearby, from Google.'
                  : 'Businesses like yours nearby, from Google.',
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textMuted,
                fontWeight: FontWeight.w500,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 16),

            if (_locked) ...[
              // Without onUpgrade the button was inert: it named the plan and
              // the price and then did nothing when tapped.
              UpgradePrompt(
                icon: Icons.trending_up_rounded,
                title: 'See how you compare',
                body:
                    'Track the businesses competing with you, watch their ratings, '
                    'and get told what to fix to overtake them.',
                plan: 'Growth',
                price: '₹399',
                onUpgrade: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const PlanScreen()),
                ),
              ),
            ] else if (_error != null) ...[
              NeuCard(
                padding: const EdgeInsets.all(15),
                child: Row(
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      size: 19,
                      color: AppColors.amber,
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSub,
                          fontWeight: FontWeight.w600,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              NeuButtonSecondary(label: 'Try again', onTap: _discover),
            ] else if (_loading) ...[
              const Expanded(
                child: Center(
                  child: CircularProgressIndicator(
                    color: AppColors.accent,
                    strokeWidth: 2,
                  ),
                ),
              ),
            ] else if (_suggestions.isEmpty) ...[
              const Expanded(
                child: Center(
                  child: Text(
                    'No nearby businesses found in your category.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ] else ...[
              GestureDetector(
                onTap: () => setState(() {
                  final allKeys = _suggestions.map(_keyOf).toSet();
                  if (_picked.containsAll(allKeys)) {
                    _picked.clear();
                  } else {
                    _picked
                      ..clear()
                      ..addAll(allKeys);
                  }
                }),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${_suggestions.length} nearby',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        _picked.containsAll(_suggestions.map(_keyOf).toSet())
                            ? 'Deselect all'
                            : 'Select all',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.accent,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  physics: const BouncingScrollPhysics(),
                  itemCount: _suggestions.length,
                  itemBuilder: (_, i) {
                    final s = _suggestions[i];
                    final key = _keyOf(s);
                    final picked = _picked.contains(key);
                    final rating = s['rating'] == null
                        ? null
                        : asDouble(s['rating']);

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: GestureDetector(
                        onTap: () => setState(() {
                          picked ? _picked.remove(key) : _picked.add(key);
                        }),
                        child: NeuCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 15,
                            vertical: 14,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 21,
                                height: 21,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(6),
                                  color: picked
                                      ? AppColors.accent
                                      : Colors.transparent,
                                  border: Border.all(
                                    color: picked
                                        ? AppColors.accent
                                        : AppColors.textHint,
                                    width: 1.6,
                                  ),
                                ),
                                child: picked
                                    ? const Icon(
                                        Icons.check_rounded,
                                        size: 15,
                                        color: Colors.white,
                                      )
                                    : null,
                              ),
                              const SizedBox(width: 13),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${s['name']}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textDark,
                                      ),
                                    ),
                                    if (s['address'] != null) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        '${s['address']}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textMuted,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              if (rating != null) ...[
                                const SizedBox(width: 10),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.star_rounded,
                                          size: 14,
                                          color: Color(0xFFFBBF24),
                                        ),
                                        const SizedBox(width: 2),
                                        Text(
                                          rating.toStringAsFixed(1),
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.textDark,
                                          ),
                                        ),
                                      ],
                                    ),
                                    Text(
                                      '${s['review_count'] ?? 0}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppColors.textHint,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 6),
              NeuButton(
                label: _saving
                    ? 'Adding…'
                    : _picked.isEmpty
                    ? 'Select businesses to track'
                    : 'Track ${_picked.length} competitor${_picked.length == 1 ? '' : 's'}',
                loading: _saving,
                onTap: (_saving || _picked.isEmpty) ? null : _add,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
