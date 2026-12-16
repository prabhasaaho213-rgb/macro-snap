import '../widgets/localized_phrase.dart';
import '../widgets/localized_text.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/haptics.dart';
import '../core/save_feedback.dart';
import '../core/theme.dart' show userNameNotifier;
import '../ui/stitch/stitch_widgets.dart';
import '../ui/stitch/stitch_tokens.dart';
import '../ui/stitch/stitch_typography.dart';
import '../models/app_badge.dart';
import '../models/bmi.dart';
import '../models/diet_profile.dart';
import '../services/badge_service.dart';
import '../services/account_partition.dart';
import '../services/crash_reporting.dart';
import '../services/currency_service.dart';
import '../services/friends_league_service.dart';
import '../services/leaderboard_remote.dart';
import '../services/leaderboard_service.dart';
import '../services/meal_store.dart';
import '../services/meal_sync_service.dart';
import '../services/subscription_service.dart';
import '../services/weight_store.dart';
import '../services/measurement_units.dart';
import '../widgets/animations.dart';
import '../widgets/badge_board.dart';
import '../widgets/snap_avatar.dart';
import 'bmi_screen.dart';
import 'diet_plan_screen.dart';
import 'subscription_screen.dart';

/// The one place that answers "what does the app know about me?" — name,
/// contact, body metrics, plan and BMI together, with a way to change each.
///
/// It deliberately reads the same stores the rest of the app does
/// ([DietPlanService], `SubscriptionService`, the `name`/`email`/`phone`
/// prefs) instead of holding its own copy, so a weight edited here and a
/// weight edited in the BMI calculator can never disagree.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  /// Seeded from the name already resolved this session, so the header does
  /// not paint "User" and then swap to the real name.
  String _name = userNameNotifier.value.isNotEmpty
      ? userNameNotifier.value
      : 'User';
  String _email = '';
  String _phone = '';

  /// Seeded from the plan bootstrap already loaded, so the badge does not
  /// paint "Free User" and then swap to "Pro Member".
  bool _subscribed = SubscriptionService.instance.isSubscribed;
  bool _isAdmin = SubscriptionService.instance.adminKnown == true;

  final _trophyChanges = Listenable.merge([
    BadgeService.instance,
    LeaderboardService.instance,
    MealStore.instance.changeNotifier,
  ]);

  static final _thousandsSeparator = RegExp(r'\B(?=(?:\d{3})+$)');

  @override
  void initState() {
    super.initState();
    // Paint from what the app already loaded (the plan is read during
    // startup) instead of showing a spinner for a frame and then replacing it
    // — that swap was the flash the page opened with.
    _subscribed = SubscriptionService.instance.isSubscribed;
    SubscriptionService.instance.addListener(_onSubscriptionChanged);
    // A weight saved in the BMI calculator (or in the diet editor) must repaint
    // this page: it is built once and kept alive, so without this it went on
    // showing the weight it opened with and the save looked lost.
    DietPlanService.instance.addListener(_onProfileChanged);
    WeightStore.instance.addListener(_onProfileChanged);
    MeasurementUnits.instance.addListener(_onProfileChanged);
    unawaited(BadgeService.instance.load());
    unawaited(_loadIdentity());
    if (DietPlanService.instance.profile == null) {
      unawaited(DietPlanService.instance.load());
    }
    if (SubscriptionService.instance.adminKnown == null) {
      unawaited(_refreshAdmin());
    }
  }

  @override
  void dispose() {
    SubscriptionService.instance.removeListener(_onSubscriptionChanged);
    DietPlanService.instance.removeListener(_onProfileChanged);
    WeightStore.instance.removeListener(_onProfileChanged);
    MeasurementUnits.instance.removeListener(_onProfileChanged);
    super.dispose();
  }

  void _onProfileChanged() {
    if (mounted) setState(() {});
  }

  /// A Pro grant can land while this screen is open (server check, admin
  /// claim). Without this the plan chip and the Pro badges stayed on the
  /// state the page was built with.
  void _onSubscriptionChanged() {
    if (!mounted) return;
    setState(() {
      _subscribed = SubscriptionService.instance.isSubscribed;
      _isAdmin = SubscriptionService.instance.adminKnown == true;
    });
  }

  Future<void> _refreshAdmin() async {
    try {
      final isAdmin = await SubscriptionService.instance.isAdmin();
      if (mounted && isAdmin != _isAdmin) setState(() => _isAdmin = isAdmin);
    } catch (e, st) {
      logError('ProfileScreen._refreshAdmin', e, st);
    }
  }

  Future<void> _changeAvatar() async {
    final plan = DietPlanService.instance;
    final chosen = await showSnapAvatarPicker(context, current: plan.avatar);
    if (chosen == null || !mounted) return;
    final ok = await plan.saveAvatar(chosen);
    if (!ok) {
      if (mounted) showSaveFailed(context);
      return;
    }
    final backedUp = await plan.syncToCloud();
    if (mounted) {
      showSaved(
        context,
        message: backedUp ? 'Avatar saved' : 'Avatar saved on this device',
      );
    }
    // The picture lives on the boards too, so push it now rather than waiting
    // for the next scored sync — but push ONLY the picture. Scoring a full
    // week re-reads every meal, habit, water log and weigh-in to recompute
    // points a new avatar cannot move, so this used to turn one tap in the
    // avatar picker into two scoring rounds.
    //
    // And only for an account that is actually somewhere: no board, no league
    // means there is no row to update and no request worth sending.
    final onBoard = LeaderboardService.instance.optIn;
    final inLeague = await FriendsLeagueService.instance.hasLeague;
    if (onBoard || inLeague) {
      unawaited(LeaderboardRemote.instance.pushAvatar());
    }
    if (mounted) setState(() {});
  }

  Future<void> _loadIdentity() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      // `nickname` is the fallback for a device where only login has written an
      // identity so far — otherwise the page would show "User" while the
      // greeting already knows the name. Repaint only when something actually
      // changed: an unconditional setState here rebuilt the whole page for
      // nothing on every open.
      final name =
          prefs.getString('name') ?? prefs.getString('nickname') ?? 'User';
      final email = prefs.getString('email') ?? '';
      final phone = AccountPartition.activeFromPrefs(prefs);
      if (name != _name || email != _email || phone != _phone) {
        setState(() {
          _name = name;
          _email = email;
          _phone = phone;
        });
      }
    } catch (e, st) {
      logError('ProfileScreen._loadIdentity', e, st);
    }
  }

  bool get _isGuest => _phone.isEmpty || _phone.startsWith('guest_');

  Future<void> _editName() async {
    final ctrl = TextEditingController(text: _name);
    ModalRoute<dynamic>? dialogRoute;
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) {
        dialogRoute = ModalRoute.of(ctx);
        return AlertDialog(
          backgroundColor: StitchTokens.surfaceContainerHigh,
          shape: RoundedRectangleBorder(
            side: StitchTokens.popupBorder,
            borderRadius: BorderRadius.circular(20),
          ),
          title: const LocalizedText(AppText.uiEditName28c6cb),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            maxLength: 15,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              hintText: appLabel(context, AppText.uiLabel69bf3d52abd7),
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const LocalizedText(AppText.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              child: const LocalizedText(AppText.save),
            ),
          ],
        );
      },
    );
    await dialogRoute?.completed;
    ctrl.dispose();
    if (newName == null || newName.isEmpty || newName == _name) return;
    final prefs = await SharedPreferences.getInstance();
    // TWO keys hold the user's name: `name` (what this page and Home show) and
    // `nickname` (set at login, and what the leaderboard publishes first).
    // Writing only `name` left every other surface on the old value — which is
    // why a rename looked like it had not saved.
    await prefs.setString('name', newName);
    await prefs.setString('nickname', newName);
    userNameNotifier.value = newName;
    if (!mounted) return;
    setState(() => _name = newName);
    showSaved(context, message: 'Name saved');
    // Same auto-sync the Settings name editor used to do.
    unawaited(
      MealSyncService.syncPreferences({'name': newName, 'nickname': newName}),
    );
    // Save it against the ACCOUNT, not just this phone: the name a fresh
    // install restores comes from the server, and without this write the
    // reinstall fetched the old registration name back.
    unawaited(LeaderboardRemote.instance.saveName(newName));
    // The public board carries this name, so push it now — but as a rename, not
    // as a scoring round: a full sync re-reads a week of meals, habits, water
    // and weigh-ins to recompute points a label cannot move. Only an account
    // that is actually on a board or in a league has a row to relabel.
    final onBoard = LeaderboardService.instance.optIn;
    final inLeague = await FriendsLeagueService.instance.hasLeague;
    if (onBoard || inLeague) {
      unawaited(LeaderboardRemote.instance.pushName(newName));
    }
  }

  /// Opens the diet profile editor and repaints with whatever came back — a
  /// new weight here must move the BMI on this screen too.
  Future<void> _openDietPlan({bool editDetails = false}) async {
    await Navigator.push(
      context,
      habitFlowRoute(DietPlanScreen(editDetailsOnly: editDetails)),
    );
    await DietPlanService.instance.load();
    if (mounted) setState(() {});
  }

  Future<void> _openSubscription() async {
    await Navigator.push(context, habitFlowRoute(const SubscriptionScreen()));
    await SubscriptionService.instance.load();
    final isAdmin = await SubscriptionService.instance.isAdmin();
    if (!mounted) return;
    setState(() {
      _subscribed = SubscriptionService.instance.isSubscribed;
      _isAdmin = isAdmin;
    });
  }

  Future<void> _openBmi() async {
    final allowed = await SubscriptionService.instance.unlocksPro();
    if (!mounted) return;
    if (!allowed) {
      await _openSubscription();
      return;
    }
    await Navigator.push(context, habitFlowRoute(const BmiScreen()));
    await DietPlanService.instance.load();
  }

  Future<void> _openTrophyCase() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: StitchTokens.surface,
    showDragHandle: true,
    builder: (context) => const SafeArea(
      child: FractionallySizedBox(
        heightFactor: 0.72,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            StitchTokens.pageMargin,
            0,
            StitchTokens.pageMargin,
            StitchTokens.gutterXl,
          ),
          child: BadgeBoard(),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final plan = DietPlanService.instance;
    return Scaffold(
      backgroundColor: StitchTokens.surface,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 448),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                StitchTokens.pageMargin,
                StitchTokens.gutterLg,
                StitchTokens.pageMargin,
                StitchTokens.gutterXl,
              ),
              children: [
                _buildHeader(),
                const SizedBox(height: StitchTokens.gutterMd),
                _buildIdentity(),
                const SizedBox(height: StitchTokens.gutterLg),
                _buildMetrics(plan),
                const SizedBox(height: StitchTokens.gutterLg),
                ListenableBuilder(
                  listenable: _trophyChanges,
                  builder: (_, _) => _buildTrophies(),
                ),
                const SizedBox(height: StitchTokens.gutterLg),
                _buildPlanShortcuts(plan.profile),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() => IconTheme.merge(
    data: const IconThemeData(weight: 700, opticalSize: 20),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Tooltip(
          message: 'Go back',
          excludeFromSemantics: true,
          child: StitchIconButton(
            icon: _ProfileSymbols.back,
            label: appLabel(context, AppText.uiLabel6aadac2f2b7a),
            onTap: () => unawaited(Navigator.maybePop(context)),
          ),
        ),
        const SizedBox(width: StitchTokens.gutterMd),
        Flexible(
          child: LocalizedText(AppText.profile,
            textAlign: TextAlign.center,
            style: StitchTypography.headlineMd.copyWith(
              color: StitchTokens.onSurface,
            ),
          ),
        ),
        const SizedBox(width: StitchTokens.gutterMd),
        Tooltip(
          message: 'Edit profile',
          excludeFromSemantics: true,
          child: StitchIconButton(
            icon: _ProfileSymbols.edit,
            label: appLabel(context, AppText.uiLabel15c4aa13037e),
            onTap: () => unawaited(_openDietPlan(editDetails: true)),
          ),
        ),
      ],
    ),
  );

  Widget _buildIdentity() {
    final name = _name.trim().isEmpty ? 'User' : _name.trim();
    final words = name.split(RegExp(r'\s+'));
    final initials = words.length == 1
        ? words.first.characters.first.toUpperCase()
        : '${words.first.characters.first}${words.last.characters.first}'
              .toUpperCase();
    final avatar = DietPlanService.instance.avatar;
    final hasAvatar = avatar != null && avatar.isNotEmpty && avatar != '😎';

    return DecoratedBox(
      decoration: StitchTokens.cardDecoration(
        color: StitchTokens.surfaceContainer,
        borderRadius: StitchTokens.borderXl,
      ),
      child: Padding(
        padding: const EdgeInsets.all(StitchTokens.gutterXl),
        child: Row(
          children: [
            Semantics(
              button: true,
              label: appLabel(context, AppText.uiLabel732392eed462),
              child: GestureDetector(
                onTap: () {
                  unawaited(Haptics.tap());
                  unawaited(_changeAvatar());
                },
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    SizedBox.square(
                      dimension: 64,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: StitchTokens.surfaceContainerHigh,
                          shape: BoxShape.circle,
                          border: Border.all(
                            width: 2,
                            color: StitchTokens.emberOrange,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(2),
                          child: hasAvatar
                              ? ClipOval(
                                  child: SnapAvatar(
                                    avatar: avatar,
                                    size: 60,
                                    fallbackInitial: name,
                                  ),
                                )
                              : Center(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: StitchTokens.gutterXs,
                                      ),
                                      child: Text(
                                        initials,
                                        style: StitchTypography.avatarInitials
                                            .copyWith(
                                              color: StitchTokens.emberOrange,
                                            ),
                                      ),
                                    ),
                                  ),
                                ),
                        ),
                      ),
                    ),
                    const Positioned(
                      right: -4,
                      bottom: -4,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: StitchTokens.primaryContainer,
                          shape: BoxShape.circle,
                        ),
                        child: SizedBox.square(
                          dimension: 24,
                          child: Icon(
                            _ProfileSymbols.camera,
                            size: 11,
                            weight: 600,
                            opticalSize: 20,
                            color: StitchTokens.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: StitchTokens.gutterLg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: StitchTokens.gutterSm,
                    runSpacing: StitchTokens.gutterXs,
                    children: [
                      GestureDetector(
                        onTap: () => unawaited(_editName()),
                        child: Text(name, style: _sectionStyle),
                      ),
                      if (_subscribed || _isAdmin) ...[
                        DecoratedBox(
                          decoration: const ShapeDecoration(
                            color: StitchTokens.surfaceContainerHigh,
                            shape: StadiumBorder(),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: StitchTokens.gutterXs,
                              horizontal: StitchTokens.gutterSm,
                            ),
                            child: LocalizedText(AppText.uiPRO7821a0,
                              style: StitchTypography.labelSm.copyWith(
                                color: StitchTokens.success,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: StitchTokens.gutterXs),
                  Text(
                    _email.isNotEmpty
                        ? _email
                        : (_isGuest ? 'Guest account' : _phone),
                    style: _secondaryText,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetrics(DietPlanService plan) {
    final bmi = plan.bmi;
    final metrics = [
      (
        'Weight',
        MeasurementUnits.instance.formatWeight(plan.weightKg),
        StitchTokens.onSurface,
      ),
      (
        'Height',
        MeasurementUnits.instance.formatHeight(plan.heightCm),
        StitchTokens.onSurface,
      ),
      (
        'Age',
        plan.profile == null ? '—' : '${plan.profile!.age} yrs',
        StitchTokens.onSurface,
      ),
      (
        'BMI',
        bmi == null ? '—' : BmiCalculator.displayValue(bmi).toStringAsFixed(1),
        StitchTokens.secondary,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: LocalizedText(AppText.uiBodyMetrics3cedee, style: _sectionStyle)),
            TextButton.icon(
              onPressed: () => unawaited(_openDietPlan(editDetails: true)),
              icon: const Icon(_ProfileSymbols.edit, size: 16),
              label: const LocalizedText(AppText.edit),
              style: TextButton.styleFrom(
                foregroundColor: StitchTokens.primary,
                padding: EdgeInsets.zero,
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: StitchTypography.labelSm,
              ),
            ),
          ],
        ),
        const SizedBox(height: StitchTokens.gutterSm),
        LayoutBuilder(
          builder: (context, constraints) {
            final tileWidth =
                (constraints.maxWidth - StitchTokens.gutterSm) / 2;
            return Wrap(
              spacing: StitchTokens.gutterSm,
              runSpacing: StitchTokens.gutterSm,
              children: [
                for (final (label, value, color) in metrics)
                  SizedBox(
                    width: tileWidth,
                    child: _metricTile(label, value, valueColor: color),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _metricTile(
    String label,
    String value, {
    Color valueColor = StitchTokens.onSurface,
  }) => DecoratedBox(
    decoration: StitchTokens.cardDecoration(
      color: StitchTokens.cardSurface,
      borderRadius: StitchTokens.borderLg,
    ),
    child: Padding(
      padding: const EdgeInsets.all(StitchTokens.gutterMd),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: _secondaryLabel),
          const SizedBox(height: StitchTokens.gutterXs),
          Text(
            value,
            style: StitchTypography.numberLg.copyWith(color: valueColor),
          ),
        ],
      ),
    ),
  );

  Widget _tileRow(List<Widget> tiles) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < tiles.length; i++) ...[
          if (i > 0) const SizedBox(width: StitchTokens.gutterSm),
          Expanded(child: tiles[i]),
        ],
      ],
    ),
  );

  Widget _buildTrophies() {
    final meals = MealStore.instance.allMeals;
    final trophies = [
      (
        label: appLabel(context, AppText.uiLabel8caa38b4f079),
        icon: _ProfileSymbols.fire,
        color: StitchTokens.emberOrange,
        unlocked: BadgeService.instance.isEarned(AppBadge.weekWarrior.id),
        requirement: 'Hit your calorie goal for 7 consecutive days',
      ),
      (
        label: appLabel(context, AppText.uiLabel866dcd98eca7),
        icon: _ProfileSymbols.verified,
        color: StitchTokens.success,
        unlocked: meals.any(
          (meal) => meal.protein + meal.carbs + meal.fats > 0,
        ),
        requirement: 'Log a meal with nutrition macros',
      ),
      (
        label: appLabel(context, AppText.uiLabel3d504833e213),
        icon: _ProfileSymbols.walk,
        color: StitchTokens.secondary,
        unlocked: LeaderboardService.instance.stepDays.values.any(
          (steps) => steps >= 10000,
        ),
        requirement: 'Record 10,000 steps in one day',
      ),
      (
        label: appLabel(context, AppText.uiLabeleeb72416b148),
        icon: _ProfileSymbols.premium,
        color: StitchTokens.primary,
        unlocked:
            meals
                .map((meal) => DateUtils.dateOnly(meal.date.toLocal()))
                .toSet()
                .length >=
            30,
        requirement: 'Log meals on 30 different days',
      ),
    ];
    final count = trophies.where((trophy) => trophy.unlocked).length;
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: LocalizedText(AppText.uiTrophies8a925d, style: _sectionStyle)),
            TextButton(
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.standard,
                foregroundColor: StitchTokens.primary,
                textStyle: StitchTypography.numberSm,
              ),
              onPressed: () => unawaited(_openTrophyCase()),
              child: LocalizedPhrase(AppPhrase.uiPhrase260ba924defd, [count.toString()]),
            ),
          ],
        ),
        const SizedBox(height: StitchTokens.gutterSm),
        _tileRow([
          for (final trophy in trophies)
            Tooltip(
              message: trophy.requirement,
              child: DecoratedBox(
                decoration: StitchTokens.cardDecoration(
                  color: StitchTokens.cardSurface,
                  borderRadius: StitchTokens.borderLg,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(StitchTokens.gutterMd),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        trophy.unlocked ? trophy.icon : _ProfileSymbols.lock,
                        size: 20,
                        weight: 700,
                        opticalSize: 20,
                        fill: trophy.unlocked ? 1 : 0,
                        color: trophy.unlocked
                            ? trophy.color
                            : StitchTokens.onSurfaceVariant,
                      ),
                      const SizedBox(height: StitchTokens.gutterXs),
                      Text(
                        trophy.label,
                        textAlign: TextAlign.center,
                        style: StitchTypography.labelSm.copyWith(
                          color: trophy.unlocked
                              ? StitchTokens.onSurface
                              : StitchTokens.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ]),
      ],
    );
  }

  Widget _buildPlanShortcuts(DietProfile? profile) {
    final goal = switch (profile?.goal) {
      Goal.loseWeight => 'Lose weight',
      Goal.maintain => 'Maintain',
      Goal.gainMuscle => 'Gain muscle',
      null => '',
    };
    final target = profile?.targetCalories.toString().replaceAll(
      _thousandsSeparator,
      ',',
    );
    final calories = profile == null
        ? 'Set your calorie and macro targets'
        : '$target kcal · '
              '${profile.goal == Goal.loseWeight ? 'Lean Cut' : goal}';
    final delta = WeightStore.instance.summary(days: 30).deltaKg;
    final weightLog = delta == null
        ? 'View BMI and weigh-ins'
        : '${delta > 0 ? '+' : ''}${MeasurementUnits.instance.formatWeightDelta(delta)} in last 30 days';
    final subscription = _isAdmin
        ? 'Lifetime Pro'
        : _subscribed
        ? 'Active · ${CurrencyService.instance.monthlyLabel}/month'
        : 'View plans';
    final activity = switch (profile?.activity) {
      ActivityLevel.sedentary => 'Sedentary',
      ActivityLevel.light => 'Lightly active',
      ActivityLevel.moderate => 'Moderately active',
      ActivityLevel.active => 'Active',
      ActivityLevel.veryActive => 'Very active',
      null => '',
    };
    final diet = switch (profile?.diet) {
      DietPreference.vegetarian => 'Vegetarian',
      DietPreference.nonVegetarian => 'Non-vegetarian',
      DietPreference.vegan => 'Vegan',
      null => '',
    };
    final personalDetails = profile == null
        ? 'Set your goals and preferences'
        : '$goal · $activity · $diet';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LocalizedText(AppText.uiPlanMetricsdec78c, style: _sectionStyle),
        const SizedBox(height: StitchTokens.gutterSm),
        StitchCardMaterial(
          color: StitchTokens.cardSurface,
          shape: const RoundedRectangleBorder(
            borderRadius: StitchTokens.borderLg,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              _shortcut(
                title: appLabel(context, AppText.uiLabel11d0c48ca814),
                subtitle: personalDetails,
                icon: Icons.tune_rounded,
                color: StitchTokens.primary,
                onTap: () => unawaited(_openDietPlan(editDetails: true)),
              ),
              _shortcutDivider,
              _shortcut(
                title: appLabel(context, AppText.uiLabelebe65e37480d),
                subtitle: calories,
                icon: _ProfileSymbols.menu,
                color: StitchTokens.emberOrange,
                onTap: () => unawaited(_openDietPlan()),
                tabular: true,
              ),
              _shortcutDivider,
              _shortcut(
                title: appLabel(context, AppText.uiLabel5d1b60c6f30e),
                subtitle: weightLog,
                icon: _ProfileSymbols.weight,
                color: StitchTokens.secondary,
                onTap: () => unawaited(_openBmi()),
                tabular: true,
              ),
              _shortcutDivider,
              _shortcut(
                title: appLabel(context, AppText.uiMacroSnapProa3d4b3),
                subtitle: subscription,
                icon: _ProfileSymbols.premium,
                color: StitchTokens.success,
                onTap: () => unawaited(_openSubscription()),
                filled: true,
              ),
            ],
          ),
        ),
      ],
    );
  }

  static const _shortcutDivider = Divider(
    height: 1,
    thickness: 1,
    color: StitchTokens.outlineVariant,
  );

  Widget _shortcut({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    bool filled = false,
    bool tabular = false,
  }) => InkWell(
    onTap: () {
      unawaited(Haptics.tap());
      onTap();
    },
    child: Padding(
      padding: const EdgeInsets.all(StitchTokens.gutterLg),
      child: Row(
        children: [
          Icon(
            icon,
            size: 20,
            weight: 700,
            opticalSize: 20,
            fill: filled ? 1 : 0,
            color: color,
          ),
          const SizedBox(width: StitchTokens.gutterMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: StitchTypography.titleMd.copyWith(
                    color: StitchTokens.onSurface,
                  ),
                ),
                const SizedBox(height: StitchTokens.gutterXs),
                Text(
                  subtitle,
                  style: tabular
                      ? _secondaryText.copyWith(
                          fontFeatures: StitchTokens.tabular,
                        )
                      : _secondaryText,
                ),
              ],
            ),
          ),
          const SizedBox(width: StitchTokens.gutterMd),
          const Icon(
            _ProfileSymbols.chevronRight,
            size: 20,
            weight: 700,
            opticalSize: 20,
            color: StitchTokens.onSurfaceVariant,
          ),
        ],
      ),
    ),
  );

  static final _sectionStyle = StitchTypography.titleLg.copyWith(
    color: StitchTokens.onSurface,
  );
  static final _secondaryText = StitchTypography.bodyMd.copyWith(
    color: StitchTokens.onSurfaceVariant,
  );
  static final _secondaryLabel = StitchTypography.labelSm.copyWith(
    color: StitchTokens.onSurfaceVariant,
  );
}

abstract final class _ProfileSymbols {
  static const _family = 'ProfileMaterialSymbols';

  static const back = IconData(0xe5c4, fontFamily: _family);
  static const chevronRight = IconData(0xe5cc, fontFamily: _family);
  static const walk = IconData(0xe536, fontFamily: _family);
  static const edit = IconData(0xf097, fontFamily: _family);
  static const fire = IconData(0xef55, fontFamily: _family);
  static const lock = IconData(0xe899, fontFamily: _family);
  static const weight = IconData(0xf039, fontFamily: _family);
  static const camera = IconData(0xe412, fontFamily: _family);
  static const menu = IconData(0xe561, fontFamily: _family);
  static const verified = IconData(0xef76, fontFamily: _family);
  static const premium = IconData(0xe7af, fontFamily: _family);
}
