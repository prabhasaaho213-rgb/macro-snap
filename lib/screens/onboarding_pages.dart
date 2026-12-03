part of 'onboarding_screen.dart';

extension _OnboardingPages on _OnboardingScreenState {
  Widget _buildPage(int i, Color textColor, Color subText, bool isDark) {
    switch (i) {
      case 0:
        return _buildWelcome(textColor, subText, isDark);
      case 1:
        return _buildName(textColor, subText, isDark);
      case 2:
        return _buildGender(textColor, subText, isDark);
      case 3:
        return _buildDialPage<int>(
          title: 'How old are you?',
          value: _age < 18 ? 18 : _age,
          display: '${_age < 18 ? 18 : _age}',
          unit: 'years',
          // 18+, not 14+: every calorie target and BMI band in the app is an
          // adult formula, and India's DPDP Act treats under-18s as children
          // (parental consent). A 14-year-old was being handed an adult deficit.
          min: 18,
          max: 100,
          step: 1,
          // Clamp what we STORE, not just what the dial paints: the dial showed
          // 18 while _age stayed 14, and Next then saved 14 as an adult
          // profile that every adult formula in the app was applied to.
          onChanged: (v) => _editDraft(() => _age = v < 18 ? 18 : v),
          textColor: textColor,
          subText: subText,
          isDark: isDark,
        );
      case 4:
        return _buildWeightDial(textColor, subText, isDark);
      case 5:
        return _buildHeightDial(textColor, subText, isDark);
      case 6:
        return _buildGoal(textColor, subText, isDark);
      case 7:
        return _buildActivity(textColor, subText, isDark);
      case 8:
        return _buildDietPreference(textColor, subText, isDark);
      default:
        return const SizedBox();
    }
  }

  // ── Animated entrance wrapper ────────────────────────────────

  Widget _animateIn(Widget child) {
    return FadeTransition(
      opacity: _entranceOpacity,
      child: SlideTransition(position: _entranceSlide, child: child),
    );
  }

  // ── Page builders ──────────────────────────────────────────────

  Widget _buildWelcome(Color textColor, Color subText, bool isDark) {
    return _animateIn(
      // Scrollable + minHeight: keeps the page vertically centered at normal
      // font sizes, but lets it scroll instead of overflowing a RenderFlex
      // at large accessibility font scales on small phones (regression-
      // tested at 2x on 320dp).
      LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  // The welcome is a CARD, not loose centred text: it gives the
                  // first screen the same surface language as Home and the
                  // profile pages, and the tinted chips answer "what does this
                  // do?" before the user types anything.
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
                    decoration: MacroSnapTheme.habitlyCard(context),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _welcomeMark(),
                        const SizedBox(height: 20),
                        Text(
                          'Welcome to\nMacroSnap',
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w900,
                            color: textColor,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Snap a meal and MacroSnap works out the calories '
                          'and macros — then builds the daily target that fits '
                          'your body and your goal.',
                          textAlign: TextAlign.center,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            color: subText,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            _welcomeChip(
                              'Snap a meal',
                              Icons.camera_alt_rounded,
                              MacroSnapTheme.neonGreen,
                            ),
                            _welcomeChip(
                              'Macros in seconds',
                              Icons.bolt_rounded,
                              MacroSnapTheme.neonPurple,
                            ),
                            _welcomeChip(
                              'Your own plan',
                              Icons.flag_rounded,
                              MacroSnapTheme.neonCyan,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The app's own mark inside a soft green halo.
  ///
  /// The first screen after the launcher used to show a camera emoji while the
  /// login screen showed the real icon; a generic glyph is the weakest thing a
  /// new user sees. The emoji stays only as the fallback for a build whose
  /// asset is missing.
  Widget _welcomeMark() {
    return Container(
      width: 88,
      height: 88,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            MacroSnapTheme.neonGreen.withValues(alpha: 0.22),
            MacroSnapTheme.neonGreen.withValues(alpha: 0.06),
            Colors.transparent,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: MacroSnapTheme.neonGreen.withValues(alpha: 0.28),
            blurRadius: 32,
            spreadRadius: 6,
          ),
        ],
      ),
      child: Center(
        child: ClipOval(
          child: Image.asset(
            'assets/branding/app_icon_512.png',
            width: 62,
            height: 62,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) =>
                const Text('📸', style: TextStyle(fontSize: 40)),
          ),
        ),
      ),
    );
  }

  /// One promise on the welcome card.
  Widget _welcomeChip(String label, IconData icon, Color colour) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: colour.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colour.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: colour),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: MacroSnapTheme.accentText(context, colour),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildName(Color textColor, Color subText, bool isDark) {
    return _animateIn(
      _buildQuestion(
        'What is your name?',
        textColor,
        Column(
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    MacroSnapTheme.neonGreen.withValues(alpha: 0.15),
                    Colors.transparent,
                  ],
                ),
              ),
              child: const Center(
                child: Text('👋', style: TextStyle(fontSize: 40)),
              ),
            ),
            const SizedBox(height: 28),
            TextField(
              controller: _nameController,
              focusNode: _nameFocus,
              textCapitalization: TextCapitalization.words,
              autofocus: true,
              // Same cap the nickname dialog uses: the greeting is the one
              // place this name is painted, and 15 characters is what fits
              // there without overflowing.
              maxLength: kNicknameMaxLength,
              maxLengthEnforcement: MaxLengthEnforcement.enforced,
              // Tapping the background closes the keyboard too.
              onTapOutside: (_) => _dismissKeyboard(),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
              decoration: InputDecoration(
                hintText: 'Enter your name',
                hintStyle: TextStyle(color: subText),
                border: UnderlineInputBorder(
                  borderSide: BorderSide(
                    color: MacroSnapTheme.neonGreen.withValues(alpha: 0.3),
                  ),
                ),
                focusedBorder: const UnderlineInputBorder(
                  borderSide: BorderSide(
                    color: MacroSnapTheme.neonGreen,
                    width: 2,
                  ),
                ),
              ),
              onChanged: (v) => _name = v.trim(),
              onSubmitted: (_) => _next(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGender(Color textColor, Color subText, bool isDark) {
    return _animateIn(
      _buildQuestion(
        'What is your gender?',
        textColor,
        Row(
          children: [
            Expanded(
              child: _genderOption(
                '👨',
                'Male',
                Gender.male,
                isDark,
                textColor,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _genderOption(
                '👩',
                'Female',
                Gender.female,
                isDark,
                textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDietPreference(Color textColor, Color subText, bool isDark) {
    return _animateIn(
      _buildQuestion(
        'Are you vegetarian or non-vegetarian?',
        textColor,
        Column(
          children: [
            Text(
              'This personalises your AI diet plans and meal suggestions.',
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14, color: subText, height: 1.5),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: _dietOption(
                    '🥦',
                    'Vegetarian',
                    DietPreference.vegetarian,
                    isDark,
                    textColor,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _dietOption(
                    '🍗',
                    'Non-Vegetarian',
                    DietPreference.nonVegetarian,
                    isDark,
                    textColor,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _dietOption(
    String emoji,
    String label,
    DietPreference value,
    bool isDark,
    Color textColor,
  ) {
    final selected = _diet == value;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        _editDraft(() => _diet = value);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 36),
        decoration: BoxDecoration(
          color: selected
              ? MacroSnapTheme.neonGreen.withValues(alpha: 0.12)
              : (isDark ? const Color(0xFF1A1A22) : Colors.white),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: selected ? MacroSnapTheme.neonGreen : Colors.transparent,
            width: 2,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: MacroSnapTheme.neonGreen.withValues(alpha: 0.15),
                    blurRadius: 20,
                    spreadRadius: 2,
                  ),
                ]
              : null,
        ),
        child: Column(
          children: [
            AnimatedScale(
              scale: selected ? 1.15 : 1.0,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              child: Text(emoji, style: const TextStyle(fontSize: 48)),
            ),
            const SizedBox(height: 12),
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _genderOption(
    String emoji,
    String label,
    Gender value,
    bool isDark,
    Color textColor,
  ) {
    final selected = _gender == value;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        _editDraft(() => _gender = value);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 36),
        decoration: BoxDecoration(
          color: selected
              ? MacroSnapTheme.neonGreen.withValues(alpha: 0.12)
              : (isDark ? const Color(0xFF1A1A22) : Colors.white),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: selected ? MacroSnapTheme.neonGreen : Colors.transparent,
            width: 2,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: MacroSnapTheme.neonGreen.withValues(alpha: 0.15),
                    blurRadius: 20,
                    spreadRadius: 2,
                  ),
                ]
              : null,
        ),
        child: Column(
          children: [
            AnimatedScale(
              scale: selected ? 1.15 : 1.0,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              child: Text(emoji, style: const TextStyle(fontSize: 48)),
            ),
            const SizedBox(height: 12),
            Text(
              label,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Cal AI-style DIAL picker pages ────────────────────────────

  Widget _buildGoal(Color textColor, Color subText, bool isDark) {
    return _animateIn(
      _buildQuestion(
        'What is your goal?',
        textColor,
        Column(
          children: [
            _goalOption(
              '🔥',
              'Lose Weight',
              'Calorie deficit for fat loss',
              Goal.loseWeight,
              isDark,
            ),
            const SizedBox(height: 12),
            _goalOption(
              '⚖️',
              'Maintain Weight',
              'Stay at your current weight',
              Goal.maintain,
              isDark,
            ),
            const SizedBox(height: 12),
            _goalOption(
              '💪',
              'Gain Muscle',
              'Calorie surplus for muscle gain',
              Goal.gainMuscle,
              isDark,
            ),
            // The BMI screen already tells an underweight user to eat a small
            // surplus; this is the same message at the moment the choice is
            // made, instead of a contradiction two screens later.
            if (_isUnderweight) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: MacroSnapTheme.neonYellow.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: MacroSnapTheme.neonYellow.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('⚠️', style: TextStyle(fontSize: 16)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Your BMI is '
                        '${BmiCalculator.displayValue(_bmi!).toStringAsFixed(1)} '
                        '— below the healthy range. A calorie deficit is not a '
                        'safe goal right now; Maintenance or a small surplus is.',
                        style: TextStyle(fontSize: 12, color: subText),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _goalOption(
    String emoji,
    String title,
    String subtitle,
    Goal value,
    bool isDark,
  ) {
    final selected = _goal == value;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        _editDraft(() => _goal = value);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected
              ? MacroSnapTheme.neonGreen.withValues(alpha: 0.12)
              : (isDark ? const Color(0xFF1A1A22) : Colors.white),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? MacroSnapTheme.neonGreen : Colors.transparent,
            width: 2,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: MacroSnapTheme.neonGreen.withValues(alpha: 0.12),
                    blurRadius: 16,
                    spreadRadius: 1,
                  ),
                ]
              : null,
        ),
        child: Row(
          children: [
            AnimatedScale(
              scale: selected ? 1.1 : 1.0,
              duration: const Duration(milliseconds: 300),
              child: Text(emoji, style: const TextStyle(fontSize: 32)),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.white
                          : const Color(0xFF1A1A1A),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: MacroSnapTheme.textSecondary(context),
                    ),
                  ),
                ],
              ),
            ),
            if (selected)
              Icon(
                Icons.check_circle_rounded,
                color: MacroSnapTheme.accentText(
                  context,
                  MacroSnapTheme.neonGreen,
                ),
                size: 24,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildActivity(Color textColor, Color subText, bool isDark) {
    final levels = [
      (ActivityLevel.sedentary, 'Sedentary', 'Desk job, little exercise'),
      (ActivityLevel.light, 'Light', '1-2 days/week exercise'),
      (ActivityLevel.moderate, 'Moderate', '3-5 days/week exercise'),
      (ActivityLevel.active, 'Active', '6-7 days/week exercise'),
      (ActivityLevel.veryActive, 'Very Active', 'Twice a day / physical job'),
    ];
    return _animateIn(
      _buildQuestion(
        'How active are you?',
        textColor,
        Column(
          children: levels.map((l) {
            final selected = _activity == l.$1;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  _editDraft(() => _activity = l.$1);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: selected
                        ? MacroSnapTheme.neonGreen.withValues(alpha: 0.12)
                        : (isDark ? const Color(0xFF1A1A22) : Colors.white),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: selected
                          ? MacroSnapTheme.neonGreen
                          : Colors.transparent,
                      width: 2,
                    ),
                    boxShadow: selected
                        ? [
                            BoxShadow(
                              color: MacroSnapTheme.neonGreen.withValues(
                                alpha: 0.12,
                              ),
                              blurRadius: 16,
                              spreadRadius: 1,
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l.$2,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: textColor,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              l.$3,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: subText),
                            ),
                          ],
                        ),
                      ),
                      if (selected)
                        Icon(
                          Icons.check_circle_rounded,
                          color: MacroSnapTheme.accentText(
                            context,
                            MacroSnapTheme.neonGreen,
                          ),
                          size: 22,
                        ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  // ── Shared widgets ──────────────────────────────────────────────

  Widget _buildQuestion(String title, Color textColor, Widget child) {
    // Centered in the ACTUAL page height (the old fixed minHeight of 400 sat
    // high on tall phones and clipped on short ones), capped in width so a
    // tablet does not stretch a one-line question across the screen.
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 28),
                    child,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
