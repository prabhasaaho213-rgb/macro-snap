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
}
