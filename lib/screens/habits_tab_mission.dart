part of 'habits_tab.dart';

// Split out of habits_tab.dart. Same library, so these builders keep access to
// the screen's private state without threading parameters through.
extension _HabitsMission on _HabitsTabState {
  // ─── MISSION CARD ──────────────────────────────────────────
  Widget _missionCard(Habit h, bool isDark, {required int index}) {
    final done = h.isCompleted(DateTime.now());
    final skipped = h.isSkipped(DateTime.now());
    final missionIcon = _missionIcon(h.emoji);
    return Padding(
      padding: const EdgeInsets.only(bottom: StitchTokens.gutterSm),
      // Clip the whole swipe tile to the card's rounded shape: the reveal
      // background is drawn edge-to-edge behind the card, so without a clip
      // its square corners show past the card's rounded corners while
      // swiping. 28px matches habitlyCard()/habitlyHeroCard().
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        // Reveal stack, bottom to top:
        //  1. Base layer in the card's own base tone — Dismissible translates
        //     the foreground card over the static reveal background, and at
        //     sub-pixel slide offsets the two never quite butt up, so a
        //     hairline of the page background can bleed through the seam.
        //     This layer guarantees any such gap shows card-tone instead.
        //  2. Static rounded outline — the moving card no longer paints its
        //     own border (a border riding the moving edge showed as a
        //     lavender seam line mid-swipe); the outline stays at the tile's
        //     true edges so the at-rest look is unchanged.
        //  3. The Dismissible (reveal backgrounds + moving card).
        child: Stack(
          children: [
            Positioned.fill(
              child: Container(color: StitchTokens.surfaceContainerLow),
            ),
            Dismissible(
              key: ValueKey('dismiss_${h.id}'),
              direction: DismissDirection.horizontal,
              background: SwipeActionBackground(rightSwipe: true),
              secondaryBackground: SwipeActionBackground(
                rightSwipe: false,
                leftLabel: done || skipped ? 'Undo' : 'Skip',
              ),
              confirmDismiss: (direction) async {
                unawaited(HapticFeedback.mediumImpact());
                if (direction == DismissDirection.startToEnd) {
                  // Swipe right → COMPLETE today's task (explicit: swiping right
                  // again on an already-completed card stays completed, it never
                  // un-completes). IDEMPOTENT: guard the add — completedDates is a
                  // List, so an unguarded add stacks a duplicate of today per swipe,
                  // and each duplicate later needs its own left swipe to undo.
                  // Mutate NOW so the state is correct, but persist AFTER the
                  // Dismissible snaps back.
                  final key = dateKey(DateTime.now());
                  if (!h.completedDates.contains(key)) {
                    h.completedDates.add(key);
                  }
                  h.skippedDates.removeWhere((k) => k == key);
                } else {
                  // Swipe left follows the Stitch gesture: skip a pending task,
                  // or undo today's completion/skip when one already exists.
                  final now = DateTime.now();
                  final key = dateKey(now);
                  final feedback = h.isCompleted(now)
                      ? '${h.name} completion undone'
                      : h.isSkipped(now)
                      ? '${h.name} skip removed'
                      : '${h.name} skipped for today';
                  if (h.isCompleted(now)) {
                    h.completedDates.removeWhere((k) => k == key);
                    h.skippedDates.removeWhere((k) => k == key);
                  } else if (h.isSkipped(now)) {
                    h.skippedDates.removeWhere((k) => k == key);
                  } else {
                    h.completedDates.removeWhere((k) => k == key);
                    h.skippedDates.add(key);
                  }
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(feedback),
                        behavior: SnackBarBehavior.floating,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  }
                }
                Future.delayed(const Duration(milliseconds: 350), () {
                  store.update(h, syncReminder: false);
                });
                return false; // Snap back — don't dismiss
              },
              // card on some GPUs while swiping, so the card itself renders as
              // plain widgets.
              child: GestureDetector(
                onTap: () {
                  HapticFeedback.mediumImpact();
                  h.toggle(DateTime.now());
                  // Completion toggle only — the reminder schedule is unchanged,
                  // so skip the zonedSchedule cancel+recreate churn.
                  store.update(h, syncReminder: false);
                },
                onLongPress: () {
                  HapticFeedback.heavyImpact();
                  _showHabitActions(context, h, isDark);
                },
                child: Container(
                  padding: const EdgeInsets.all(StitchTokens.gutterLg),
                  // The MOVING card keeps its rounded corners so the swiping card
                  // has soft edges (a flat rectangle reads as a glitch mid-swipe).
                  // No border though — a card-painted border rode the moving edge
                  // as a lavender seam line. The square reveal sits flush behind,
                  // the base layer catches sub-pixel gaps, and the static outline
                  // (in the Stack above) owns the at-rest border.
                  decoration: const BoxDecoration(
                    color: StitchTokens.surfaceContainerLow,
                    borderRadius: StitchTokens.borderLg,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: StitchTokens.surfaceContainerHigh,
                          borderRadius: StitchTokens.borderMd,
                        ),
                        child: RepaintBoundary(
                          child: missionIcon == null
                              ? Text(
                                  h.emoji,
                                  style: const TextStyle(fontSize: 20),
                                )
                              : Icon(missionIcon, size: 22, color: h.color),
                        ),
                      ),
                      const SizedBox(width: StitchTokens.gutterMd),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              h.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: StitchTokens.fontBody,
                                fontSize: 15,
                                height: 20 / 15,
                                fontWeight: FontWeight.w600,
                                color: StitchTokens.onSurface,
                              ),
                            ),
                            const SizedBox(height: StitchTokens.gutterXs),
                            Semantics(
                              label: '${h.currentStreak()} day streak',
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.local_fire_department_rounded,
                                    size: 15,
                                    color: h.currentStreak() > 0
                                        ? StitchTokens.emberOrange
                                        : StitchTokens.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 2),
                                  Text(
                                    '${h.currentStreak()}d',
                                    style: StitchTokens.numberSm.copyWith(
                                      color: h.currentStreak() > 0
                                          ? StitchTokens.emberOrange
                                          : StitchTokens.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: StitchTokens.gutterSm),
                      Text(
                        done
                            ? 'Done'
                            : skipped
                            ? 'Skipped'
                            : 'Pending',
                        style: StitchTokens.labelSm.copyWith(
                          color: done
                              ? StitchTokens.success
                              : skipped
                              ? StitchTokens.onSurfaceVariant
                              : StitchTokens.emberOrange,
                        ),
                      ),
                      Icon(
                        done
                            ? Icons.check_circle_rounded
                            : skipped
                            ? Icons.do_not_disturb_on_outlined
                            : Icons.radio_button_unchecked_rounded,
                        color: done
                            ? StitchTokens.success
                            : StitchTokens.onSurfaceVariant,
                        size: 22,
                      ),
                      ReorderableDragStartListener(
                        index: index,
                        child: const Padding(
                          padding: EdgeInsets.only(left: 4),
                          child: Icon(
                            Icons.drag_handle_rounded,
                            color: StitchTokens.onSurfaceVariant,
                            size: 22,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData? _missionIcon(String emoji) => switch (emoji) {
    '💧' => Icons.water_drop_rounded,
    '🏃' => Icons.directions_run_rounded,
    '🍎' || '🍽️' => Icons.restaurant_rounded,
    '😴' => Icons.bedtime_rounded,
    '🧘' => Icons.self_improvement_rounded,
    '🥚' || '🎸' => Icons.fitness_center_rounded,
    '📚' => Icons.menu_book_rounded,
    '🎯' => Icons.track_changes_rounded,
    '⚡' || '🌙' => Icons.bolt_rounded,
    '❤️' => Icons.favorite_rounded,
    '☕' => Icons.local_cafe_rounded,
    _ => null,
  };

  Widget _actionTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: StitchTokens.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 13,
                      color: MacroSnapTheme.textTertiary(context),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
