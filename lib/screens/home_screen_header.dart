part of 'home_screen.dart';

// Split out of home_screen.dart. Same library, so these builders keep access to
// the screen's private state without threading parameters through.
extension _HomeHeader on _HomeScreenState {
  // ─── HEADER ────────────────────────────────────────────────
  Widget _buildHeader(BuildContext context, bool isDark) {
    final now = DateTime.now();
    final greeting = now.hour < 12
        ? 'Good morning'
        : now.hour < 18
        ? 'Good afternoon'
        : 'Good evening';
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  greeting,
                  style: StitchTokens.labelLg.copyWith(
                    color: StitchTokens.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _name.isNotEmpty ? _name : 'MacroSnap',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: StitchTokens.headlineLg.copyWith(
                    color: StitchTokens.onSurface,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                label: '$_calorieStreak day meal streak',
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: StitchTokens.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.local_fire_department_rounded,
                        size: 16,
                        color: StitchTokens.emberOrange,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${_calorieStreak}d',
                        style: StitchTokens.monoSm.copyWith(
                          color: StitchTokens.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              // Scans remaining badge (Habitly neon pill style). It renders the
              // one value ScanGate publishes, so it cannot flicker between a
              // stale free count and the server's "Unlimited".
              ValueListenableBuilder<int?>(
                valueListenable: ScanGate.remaining,
                builder: (context, scans, _) {
                  final count = scans;
                  final unknown = count == null;
                  final pro = SubscriptionService.instance.isPro;
                  return StitchBadge(
                    value: !pro
                        ? 'Pro only'
                        : unknown
                        ? '—'
                        : '$count',
                    label: !pro
                        ? 'MacroSnap Pro required to scan'
                        : unknown
                        ? 'Scans remaining loading'
                        : '$count of ${ScanGate.dailyLimit} scans left today',
                  );
                },
              ),
              const SizedBox(width: 8),
              ScaleOnPress(
                onTap: () => Navigator.push(
                  context,
                  habitFlowRoute(const SettingsScreen()),
                ),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: StitchTokens.surfaceContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.settings_rounded,
                    size: 20,
                    color: StitchTokens.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
