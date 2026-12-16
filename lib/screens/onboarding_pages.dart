part of 'onboarding_screen.dart';

extension _OnboardingPages on _OnboardingScreenState {
  Widget _buildPage(int page) {
    final content = switch (page) {
      0 => _welcome(),
      1 => _bodyAndGoal(),
      _ => _activityAndDiet(),
    };
    return FadeTransition(
      opacity: _entranceOpacity,
      child: SlideTransition(position: _entranceSlide, child: content),
    );
  }

  Widget _welcome() => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 448),
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: StitchTokens.pageMargin,
          vertical: StitchTokens.gutterXl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(StitchTokens.gutterXl),
              decoration: StitchTokens.cardDecoration(
                color: StitchTokens.cardSurface,
                borderRadius: StitchTokens.borderXl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _setupBrandHeader(),
                  const SizedBox(height: StitchTokens.gutterLg),
                  LocalizedText(AppText.uiWhatShouldWeCallYou,
                    style: StitchTokens.displayLgMobile.copyWith(
                      color: StitchTokens.onSurface,
                    ),
                  ),
                  const SizedBox(height: StitchTokens.gutterSm),
                  const LocalizedText(AppText.uiWeUseYourNameForDailyCheck727e45,
                    style: TextStyle(
                      fontFamily: StitchTokens.fontBody,
                      fontSize: 14,
                      height: 20 / 14,
                      color: StitchTokens.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: StitchTokens.gutterLg),
                  Row(
                    children: [
                      _SetupFeature(
                        icon: Icons.photo_camera,
                        label: appLabel(context, AppText.uiLabel321730892ca3),
                        color: StitchTokens.emberOrange,
                      ),
                      SizedBox(width: 8),
                      _SetupFeature(
                        icon: Icons.local_fire_department,
                        label: appLabel(context, AppText.uiLabel27445f6ab61d),
                        color: StitchTokens.secondary,
                      ),
                      SizedBox(width: 8),
                      _SetupFeature(
                        icon: Icons.directions_walk,
                        label: appLabel(context, AppText.habits),
                        color: StitchTokens.success,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: StitchTokens.gutterLg),
            Container(
              padding: const EdgeInsets.all(StitchTokens.gutterXl),
              decoration: StitchTokens.cardDecoration(
                color: StitchTokens.cardSurface,
                borderRadius: StitchTokens.borderXl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _nameController,
                    builder: (context, value, _) {
                      final name = value.text.trim();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Flexible(
                                child: LocalizedText(AppText.uiFirstNameOrNickname,
                                  style: StitchTokens.labelLg,
                                ),
                              ),
                              Text(
                                '${value.text.characters.length}/20',
                                style: StitchTokens.monoSm.copyWith(
                                  color: StitchTokens.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: StitchTokens.gutterSm),
                          TextField(
                            controller: _nameController,
                            focusNode: _nameFocus,
                            textCapitalization: TextCapitalization.words,
                            maxLength: 20,
                            textInputAction: TextInputAction.next,
                            onSubmitted: (_) {
                              _dismissKeyboard();
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                final avatarContext =
                                    _avatarSectionKey.currentContext;
                                if (avatarContext != null) {
                                  Scrollable.ensureVisible(
                                    avatarContext,
                                    duration: const Duration(milliseconds: 250),
                                    alignment: 0.1,
                                  );
                                }
                              });
                            },
                            onTapOutside: (_) => _dismissKeyboard(),
                            style: StitchTokens.titleMd.copyWith(
                              color: StitchTokens.onSurface,
                            ),
                            decoration: InputDecoration(
                              hintText: appLabel(context, AppText.uiLabel0421de120444),
                              counterText: '',
                              filled: true,
                              fillColor: StitchTokens.surfaceContainer,
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: StitchTokens.borderLg,
                                borderSide: BorderSide(
                                  color: StitchTokens.outlineVariant,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: StitchTokens.borderLg,
                                borderSide: BorderSide(
                                  color: StitchTokens.primary,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: StitchTokens.gutterSm),
                          Row(
                            children: [
                              const Icon(
                                Icons.person_outline_rounded,
                                size: 24,
                                color: StitchTokens.primary,
                              ),
                              const SizedBox(width: StitchTokens.gutterSm),
                              Expanded(
                                child: Text(
                                  name.isEmpty
                                      ? appLabel(context, AppText.uiLabelaab6f4ec0936)
                                      : "Hey $name, let's build your plan.",
                                  style: StitchTokens.bodyMd.copyWith(
                                    color: StitchTokens.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: StitchTokens.gutterLg),
                  Row(
                    key: _avatarSectionKey,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Flexible(
                        child: LocalizedText(AppText.chooseYourAvatar,
                          style: TextStyle(
                            fontFamily: StitchTokens.fontBody,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: StitchTokens.onSurface,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          SnapAvatars.byStored(_selectedAvatar)?.label ??
                              appLabel(context, AppText.uiLabelad406f65c17b),
                          textAlign: TextAlign.end,
                          style: StitchTokens.monoSm.copyWith(
                            color: StitchTokens.emberOrange,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: StitchTokens.gutterSm),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      const gap = 8.0;
                      final tile = (constraints.maxWidth - gap * 3) / 4;
                      return Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: [
                          for (final avatar in SnapAvatars.all)
                            Semantics(
                              button: true,
                              selected:
                                  _selectedAvatar ==
                                  SnapAvatars.encode(avatar.id),
                              label: '${avatar.label} avatar',
                              child: SizedBox.square(
                                dimension: tile,
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    borderRadius: StitchTokens.borderXl,
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      _editDraft(() {
                                        _selectedAvatar = SnapAvatars.encode(
                                          avatar.id,
                                        );
                                        _avatarChanged = true;
                                      });
                                    },
                                    child: AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 180,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            _selectedAvatar ==
                                                SnapAvatars.encode(avatar.id)
                                            ? StitchTokens.primaryContainer
                                            : StitchTokens.surfaceContainer,
                                        borderRadius: StitchTokens.borderXl,
                                        border: Border.all(
                                          color:
                                              _selectedAvatar ==
                                                  SnapAvatars.encode(avatar.id)
                                              ? StitchTokens.onSurface
                                              : StitchTokens.outlineVariant,
                                          width:
                                              _selectedAvatar ==
                                                  SnapAvatars.encode(avatar.id)
                                              ? 2
                                              : 1,
                                        ),
                                      ),
                                      child: Center(
                                        child: ExcludeSemantics(
                                          child: SnapAvatar(
                                            avatar: SnapAvatars.encode(
                                              avatar.id,
                                            ),
                                            size: tile * 0.76,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _setupBrandHeader() => SizedBox(
    width: double.infinity,
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: StitchTokens.gutterMd,
          runSpacing: 8,
          children: [
            const Icon(
              Icons.photo_camera_rounded,
              size: 40,
              color: StitchTokens.emberOrange,
            ),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LocalizedText(AppText.uiMACROSNAPeb2be1,
                  style: TextStyle(
                    fontFamily: StitchTokens.fontBody,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1,
                    color: StitchTokens.emberOrange,
                  ),
                ),
                SizedBox(height: 4),
                LocalizedText(AppText.ui60SecSetup,
                  style: TextStyle(
                    fontFamily: StitchTokens.fontMono,
                    fontSize: 12,
                    color: StitchTokens.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ],
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: const BoxDecoration(
            color: StitchTokens.surfaceContainerHigh,
            borderRadius: BorderRadius.all(Radius.circular(999)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.auto_awesome,
                size: 14,
                color: StitchTokens.primary,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: LocalizedText(AppText.uiPersonalized,
                  style: StitchTokens.labelSm.copyWith(
                    color: StitchTokens.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Future<void> _editMetric({required bool weight}) async {
    if (ModalRoute.of(context)?.isCurrent != true) return;
    var metric = weight ? _weight : _height;
    var metricUnits = weight ? _isKg : _isCm;
    final selected = await showDialog<({double value, bool metricUnits})>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, update) {
          final units = MeasurementUnits.instance;
          final min = weight
              ? (metricUnits ? 30 : 66)
              : (metricUnits ? 100 : 48);
          final max = weight
              ? (metricUnits ? 200 : 440)
              : (metricUnits ? 220 : 84);
          return AlertDialog(
            scrollable: true,
            backgroundColor: StitchTokens.surfaceContainer,
            shape: const RoundedRectangleBorder(
              borderRadius: StitchTokens.borderXl,
              side: StitchTokens.popupBorder,
            ),
            title: Text(
              weight ? 'Weight' : 'Height',
              style: StitchTokens.titleLg,
            ),
            content: _metricDial(
              key: ValueKey(metricUnits),
              unit: weight
                  ? (metricUnits ? 'kg' : 'lb')
                  : (metricUnits ? 'cm' : 'in'),
              min: min,
              max: max,
              value:
                  (metricUnits
                          ? metric
                          : weight
                          ? units.weightForDisplay(metric, metric: false)
                          : units.heightForDisplay(metric, metric: false))
                      .round(),
              onToggle: () => update(() => metricUnits = !metricUnits),
              onSelected: (value) => update(
                () => metric = metricUnits
                    ? value.toDouble()
                    : weight
                    ? units.weightToKg(value.toDouble(), metric: false)
                    : units.heightToCm(value.toDouble(), metric: false),
              ),
            ),
            actions: [
              FilledButton.tonal(
                style: FilledButton.styleFrom(
                  shape: const StadiumBorder(),
                  backgroundColor: StitchTokens.surfaceContainerHigh,
                  foregroundColor: StitchTokens.onSurface,
                ),
                onPressed: () => Navigator.pop(dialogContext),
                child: const LocalizedText(AppText.cancel),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  shape: const StadiumBorder(),
                  backgroundColor: StitchTokens.primaryContainer,
                  foregroundColor: StitchTokens.onPrimaryContainer,
                ),
                onPressed: () => Navigator.pop(dialogContext, (
                  value: metric,
                  metricUnits: metricUnits,
                )),
                child: const LocalizedText(AppText.save),
              ),
            ],
          );
        },
      ),
    );
    if (!mounted || selected == null) return;
    if (weight) {
      await MeasurementUnits.instance.setWeightIsKg(selected.metricUnits);
    } else {
      await MeasurementUnits.instance.setHeightIsCm(selected.metricUnits);
    }
    if (!mounted) return;
    _editDraft(() {
      if (weight) {
        _weight = selected.value;
        _isKg = selected.metricUnits;
      } else {
        _height = selected.value;
        _isCm = selected.metricUnits;
      }
    });
  }

  Widget _bodyAndGoal() {
    return ListView(
      padding: const EdgeInsets.all(StitchTokens.pageMargin),
      children: [
        const LocalizedText(AppText.uiYourBodyGoal, style: StitchTokens.headlineLg),
        const SizedBox(height: StitchTokens.gutterXs),
        LocalizedText(AppText.uiUsedToCalculateYourDailyCalorieAnd1a4a75,
          style: StitchTokens.bodyMd.copyWith(
            color: StitchTokens.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: StitchTokens.gutterXl),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _measurementCard(
                label: appLabel(context, AppText.weight),
                value:
                    (_isKg
                            ? _weight
                            : MeasurementUnits.instance.weightForDisplay(
                                _weight,
                                metric: false,
                              ))
                        .round(),
                unit: _isKg ? 'kg' : 'lb',
                accent: StitchTokens.primary,
                onTap: () => _editMetric(weight: true),
              ),
            ),
            const SizedBox(width: StitchTokens.gutterMd),
            Expanded(
              child: _measurementCard(
                label: appLabel(context, AppText.height),
                value:
                    (_isCm
                            ? _height
                            : MeasurementUnits.instance.heightForDisplay(
                                _height,
                                metric: false,
                              ))
                        .round(),
                unit: _isCm ? 'cm' : 'in',
                accent: StitchTokens.secondary,
                onTap: () => _editMetric(weight: false),
              ),
            ),
          ],
        ),
        const SizedBox(height: StitchTokens.gutterXl),
        const LocalizedText(AppText.uiPrimaryGoal, style: StitchTokens.titleLg),
        const SizedBox(height: StitchTokens.gutterSm),
        _goalCard(
          Goal.loseWeight,
          appLabel(context, AppText.uiLabel4ac602ecf289),
          appLabel(context, AppText.uiLabel09f27c4f1841),
        ),
        const SizedBox(height: StitchTokens.gutterSm),
        _goalCard(
          Goal.maintain,
          appLabel(context, AppText.uiLabelcbb096466f0b),
          appLabel(context, AppText.uiLabel2f9b6851399f),
        ),
        const SizedBox(height: StitchTokens.gutterSm),
        _goalCard(
          Goal.gainMuscle,
          appLabel(context, AppText.uiLabel442ea366393f),
          appLabel(context, AppText.uiLabel3a116d2248c3),
        ),
      ],
    );
  }

  Widget _measurementCard({
    required String label,
    required int value,
    required String unit,
    required Color accent,
    required VoidCallback onTap,
  }) => Semantics(
    button: true,
    label: 'Edit $label',
    child: StitchSurface(
      color: StitchTokens.surfaceContainer,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  label,
                  style: StitchTokens.labelSm.copyWith(
                    color: StitchTokens.onSurfaceVariant,
                  ),
                ),
              ),
              Text(unit, style: StitchTokens.numberSm.copyWith(color: accent)),
            ],
          ),
          const SizedBox(height: StitchTokens.gutterSm),
          Text('$value', style: StitchTokens.displayLgMobile),
        ],
      ),
    ),
  );

  Widget _goalCard(Goal goal, String title, String description) {
    final selected = _goal == goal;
    return Semantics(
      selected: selected,
      button: true,
      child: StitchSurface(
        color: StitchTokens.cardSurface,
        borderColor: selected ? StitchTokens.emberOrange : Colors.transparent,
        onTap: () => _editDraft(() => _goal = goal),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: StitchTokens.titleMd),
                  const SizedBox(height: StitchTokens.gutterXs),
                  Text(
                    description,
                    style: StitchTokens.bodyMd.copyWith(
                      color: StitchTokens.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: StitchTokens.gutterMd),
            Icon(
              selected
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_off_rounded,
              size: 20,
              color: selected
                  ? StitchTokens.emberOrange
                  : StitchTokens.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }

  Widget _activityAndDiet() {
    final preview = DietProfile(
      weightKg: _weight,
      heightCm: _height,
      age: _age,
      gender: _gender,
      goal: _goal,
      activity: _activity,
      diet: _diet,
    );
    final calories = preview.targetCalories.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );
    return ListView(
      padding: const EdgeInsets.all(StitchTokens.pageMargin),
      children: [
        const LocalizedText(AppText.uiActivityDiet, style: StitchTokens.headlineLg),
        const SizedBox(height: StitchTokens.gutterXs),
        LocalizedText(AppText.uiFinalStepToTailorYourDailyCaloriee2bcc5,
          style: StitchTokens.bodyMd.copyWith(
            color: StitchTokens.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: StitchTokens.gutterXl),
        Row(
          children: [
            const Expanded(
              child: LocalizedText(AppText.activityLevel, style: StitchTokens.titleLg),
            ),
            TextButton(
              onPressed: _showOnboardingDetails,
              style: TextButton.styleFrom(
                foregroundColor: StitchTokens.secondary,
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                padding: EdgeInsets.zero,
              ),
              child: const LocalizedText(AppText.uiMoreOptions, style: StitchTokens.labelLg),
            ),
          ],
        ),
        const SizedBox(height: StitchTokens.gutterSm),
        _activityCard(
          ActivityLevel.light,
          appLabel(context, AppText.uiLabelc95965cac6c5),
          appLabel(context, AppText.uiLabel67c6ef3f6182),
        ),
        const SizedBox(height: StitchTokens.gutterSm),
        _activityCard(
          ActivityLevel.moderate,
          appLabel(context, AppText.uiLabela6dd2e93f0b1),
          appLabel(context, AppText.uiLabelcc36b8d00739),
        ),
        const SizedBox(height: StitchTokens.gutterSm),
        _activityCard(
          ActivityLevel.veryActive,
          appLabel(context, AppText.uiLabel57c2aae3372d),
          appLabel(context, AppText.uiLabela751bf1de34d),
        ),
        if (_activity == ActivityLevel.sedentary ||
            _activity == ActivityLevel.active) ...[
          const SizedBox(height: StitchTokens.gutterSm),
          _activityCard(
            _activity,
            _activity == ActivityLevel.sedentary
                ? appLabel(context, AppText.uiLabel44caab438353)
                : appLabel(context, AppText.uiLabel29fdf7711d40),
            _activity == ActivityLevel.sedentary
                ? appLabel(context, AppText.uiLabelf0c23d4373c2)
                : appLabel(context, AppText.uiLabel549ef76ed167),
          ),
        ],
        const SizedBox(height: StitchTokens.gutterXl),
        const LocalizedText(AppText.uiDietPreference, style: StitchTokens.titleLg),
        const SizedBox(height: StitchTokens.gutterSm),
        Row(
          children: [
            for (final diet in DietPreference.values) ...[
              if (diet != DietPreference.vegetarian)
                const SizedBox(width: StitchTokens.gutterSm),
              Expanded(child: _dietSegment(diet)),
            ],
          ],
        ),
        const SizedBox(height: StitchTokens.gutterXl),
        Semantics(
          button: true,
          label: appLabel(context, AppText.uiLabel5caef3292fa5),
          child: StitchSurface(
            color: StitchTokens.surfaceContainer,
            radius: StitchTokens.radiusXl,
            onTap: _showOnboardingDetails,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LocalizedText(AppText.uiYOURDAILYTARGET089b55,
                        style: StitchTokens.labelSm.copyWith(
                          color: StitchTokens.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: StitchTokens.gutterXs),
                      LocalizedPhrase(AppPhrase.uiPhrasecadce213366e, [calories.toString()],
                        style: StitchTokens.numberLg.copyWith(
                          color: StitchTokens.emberOrange,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${preview.targetProtein.round()}P · ${preview.targetCarbs.round()}C · ${preview.targetFats.round()}F',
                  style: StitchTokens.numberSm.copyWith(
                    color: StitchTokens.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _activityCard(
    ActivityLevel level,
    String title,
    String description, {
    VoidCallback? onTap,
  }) {
    final selected = _activity == level;
    return Semantics(
      selected: selected,
      button: true,
      child: StitchSurface(
        color: StitchTokens.cardSurface,
        borderColor: selected ? StitchTokens.emberOrange : Colors.transparent,
        onTap: onTap ?? () => _editDraft(() => _activity = level),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: StitchTokens.titleMd),
                  const SizedBox(height: StitchTokens.gutterXs),
                  Text(
                    description,
                    style: StitchTokens.bodyMd.copyWith(
                      color: StitchTokens.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: StitchTokens.gutterMd),
            Icon(
              selected
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_off_rounded,
              size: 20,
              color: selected
                  ? StitchTokens.emberOrange
                  : StitchTokens.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }

  Widget _dietSegment(DietPreference diet) {
    final selected = _diet == diet;
    final label = switch (diet) {
      DietPreference.vegetarian => 'Vegetarian',
      DietPreference.nonVegetarian => 'Non-veg',
      DietPreference.vegan => 'Vegan',
    };
    return Semantics(
      selected: selected,
      button: true,
      child: StitchSurface(
        color: StitchTokens.cardSurface,
        borderColor: selected ? StitchTokens.emberOrange : Colors.transparent,
        radius: StitchTokens.radiusLg,
        padding: const EdgeInsets.symmetric(
          horizontal: StitchTokens.gutterSm,
          vertical: StitchTokens.gutterMd,
        ),
        onTap: () => _editDraft(() => _diet = diet),
        child: Center(
          child: Text(
            label,
            style: StitchTokens.labelLg.copyWith(
              color: selected
                  ? StitchTokens.onSurface
                  : StitchTokens.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showOnboardingDetails() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: StitchTokens.surface,
    shape: const RoundedRectangleBorder(
      side: StitchTokens.popupBorder,
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(StitchTokens.radiusXl),
      ),
    ),
    builder: (sheetContext) => StatefulBuilder(
      builder: (sheetContext, updateSheet) => SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            StitchTokens.pageMargin,
            StitchTokens.gutterXl,
            StitchTokens.pageMargin,
            MediaQuery.viewInsetsOf(sheetContext).bottom +
                StitchTokens.gutterXl,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const LocalizedText(AppText.uiMoreDetails, style: StitchTokens.headlineLg),
                const SizedBox(height: StitchTokens.gutterXl),
                const LocalizedText(AppText.activityLevel, style: StitchTokens.titleLg),
                const SizedBox(height: StitchTokens.gutterSm),
                for (final level in ActivityLevel.values) ...[
                  _activityCard(
                    level,
                    switch (level) {
                      ActivityLevel.sedentary => appLabel(context, AppText.uiLabel44caab438353),
                      ActivityLevel.light => appLabel(context, AppText.uiLabelc95965cac6c5),
                      ActivityLevel.moderate => appLabel(context, AppText.uiLabela6dd2e93f0b1),
                      ActivityLevel.active => appLabel(context, AppText.uiLabel29fdf7711d40),
                      ActivityLevel.veryActive => appLabel(context, AppText.uiLabel57c2aae3372d),
                    },
                    switch (level) {
                      ActivityLevel.sedentary =>
                        appLabel(context, AppText.uiLabelf0c23d4373c2),
                      ActivityLevel.light =>
                        appLabel(context, AppText.uiLabel67c6ef3f6182),
                      ActivityLevel.moderate =>
                        appLabel(context, AppText.uiLabelcc36b8d00739),
                      ActivityLevel.active =>
                        appLabel(context, AppText.uiLabel549ef76ed167),
                      ActivityLevel.veryActive =>
                        appLabel(context, AppText.uiLabela751bf1de34d),
                    },
                    onTap: () {
                      _editDraft(() => _activity = level);
                      updateSheet(() {});
                    },
                  ),
                  const SizedBox(height: StitchTokens.gutterSm),
                ],
                const SizedBox(height: StitchTokens.gutterLg),
                DropdownButtonFormField<int>(
                  initialValue: _age,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: appLabel(context, AppText.age)),
                  items: [
                    for (var age = 18; age <= 100; age++)
                      DropdownMenuItem(value: age, child: LocalizedPhrase(AppPhrase.uiPhrase22825b28ba3c, [age.toString()])),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    _editDraft(() => _age = value);
                    updateSheet(() {});
                  },
                ),
                const SizedBox(height: StitchTokens.gutterLg),
                const LocalizedText(AppText.uiSexForCalorieEstimates,
                  style: StitchTokens.titleLg,
                ),
                const SizedBox(height: StitchTokens.gutterSm),
                Row(
                  children: [
                    for (final gender in Gender.values) ...[
                      if (gender != Gender.values.first)
                        const SizedBox(width: StitchTokens.gutterSm),
                      Expanded(
                        child: StitchSurface(
                          color: StitchTokens.cardSurface,
                          borderColor: _gender == gender
                              ? StitchTokens.emberOrange
                              : Colors.transparent,
                          onTap: () {
                            _editDraft(() => _gender = gender);
                            updateSheet(() {});
                          },
                          child: Center(
                            child: Text(
                              gender == Gender.male ? 'Male' : 'Female',
                              style: StitchTokens.labelLg,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: StitchTokens.gutterXl),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    child: const LocalizedText(AppText.done),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _metricDial({
    required Key key,
    required String unit,
    required int min,
    required int max,
    required int value,
    required VoidCallback onToggle,
    required ValueChanged<int> onSelected,
  }) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      _DialPicker(
        key: key,
        currentIndex: value.clamp(min, max) - min,
        itemCount: max - min + 1,
        onSelected: (index) => onSelected(index + min),
        labelBuilder: (index) => '${index + min} $unit',
      ),
      const SizedBox(height: StitchTokens.gutterSm),
      TextButton(onPressed: onToggle, child: LocalizedPhrase(AppPhrase.uiPhrase1e4158c6b01c, [unit.toString()])),
    ],
  );
}

class _SetupFeature extends StatelessWidget {
  const _SetupFeature({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: StitchTokens.cardDecoration(
        color: StitchTokens.cardSurface,
        borderRadius: StitchTokens.borderLg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 4),
          Text(
            label,
            style: StitchTokens.labelSm.copyWith(color: StitchTokens.onSurface),
          ),
        ],
      ),
    ),
  );
}
