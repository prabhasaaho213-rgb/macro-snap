part of 'leaderboard_screen.dart';

/// What the join sheet returns: the state to file under, and the district.
class _LeaderboardLocation {
  final String stateKey;
  final String district;

  const _LeaderboardLocation({required this.stateKey, required this.district});
}

/// District dropdown value that swaps the list for a text field.
const String _kOtherDistrict = '__other__';

/// One-step join: a state from a fixed list, then one of that state's districts.
///
/// The district is picked from a list rather than typed because it is part of
/// the board's path: "Pune", "pune" and "Poona" typed by three people made
/// three half-empty boards. "Other (type it)" keeps an area the list does not
/// carry possible, filed exactly as the old free-text field did.
///
/// The sheet is opaque and scrollable on purpose. The page underneath kept
/// repainting through the transparent route while the sheet opened, closed or
/// moved for the keyboard, which looked like two screens blended together.
class _JoinSheet extends StatefulWidget {
  final String? initialStateKey;
  final String? initialDistrict;

  const _JoinSheet({this.initialStateKey, this.initialDistrict});

  @override
  State<_JoinSheet> createState() => _JoinSheetState();
}

class _JoinSheetState extends State<_JoinSheet> {
  late String? _stateKey = widget.initialStateKey;
  late String _country = widget.initialStateKey == null
      ? _defaultCountry()
      : LeaderboardLocations.countryCode(widget.initialStateKey);
  String? _pickedDistrict;
  bool _customDistrict = false;
  final TextEditingController _districtText = TextEditingController();

  String _defaultCountry() {
    final code = WidgetsBinding.instance.platformDispatcher.locale.countryCode
        ?.toLowerCase();
    return LeaderboardLocations.countries.any((country) => country.key == code)
        ? code!
        : 'in';
  }

  List<LocationOption> get _regions => _country == 'in'
      ? LeaderboardRemote.states
      : LeaderboardLocations.regions(_country);

  List<String> get _districts {
    if (_country == 'in') return LeaderboardRemote.districtsFor(_stateKey);
    final options = LeaderboardLocations.districts(_stateKey);
    return options.isEmpty
        ? ['whole-region']
        : options.map((area) => area.key).toList();
  }

  String _districtName(String key) =>
      LeaderboardLocations.districtName(_stateKey, key) ?? key;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialDistrict?.trim() ?? '';
    if (initial.isEmpty) return;
    final slug = LeaderboardRemote.slug(initial);
    final match = _districts.where((d) => LeaderboardRemote.slug(d) == slug);
    if (match.isNotEmpty) {
      _pickedDistrict = match.first;
    } else {
      // Filed before this list existed, or an area the list does not carry.
      // Keep the name, shown as the typed value it is.
      _customDistrict = true;
      _districtText.text = initial;
    }
  }

  @override
  void dispose() {
    _districtText.dispose();
    super.dispose();
  }

  bool get _hasDistrict => _customDistrict
      ? LeaderboardRemote.slug(_districtText.text).length >= 3
      : _pickedDistrict != null;

  bool get _canSave => _stateKey != null && _hasDistrict;

  /// Country, state and district each open the same searchable list: Uttar
  /// Pradesh alone has 75 districts, and scrolling a dropdown to reach one is
  /// worse than typing two letters.
  Future<void> _pickCountry() async {
    final countries = LeaderboardLocations.countries;
    final picked = await _showSearchPicker<String>(
      context: context,
      title: 'Country',
      hint: 'Search a country',
      items: countries.isEmpty
          ? ['in']
          : countries.map((country) => country.key).toList(),
      labelOf: LeaderboardLocations.countryName,
      selected: _country,
      note: 'Worldwide location data from GeoNames (CC BY 4.0).',
    );
    if (picked == null || !mounted || picked == _country) return;
    setState(() {
      _country = picked;
      _stateKey = null;
      _clearDistrict();
    });
  }

  Future<void> _pickState() async {
    ({String key, String name})? selected;
    for (final state in _regions) {
      if (state.key == _stateKey) selected = state;
    }
    final picked = await _showSearchPicker<({String key, String name})>(
      context: context,
      title: 'State or region',
      hint: 'Search a state or region',
      items: _regions,
      labelOf: (state) => state.name,
      selected: selected,
    );
    if (picked == null || !mounted || picked.key == _stateKey) return;
    setState(() {
      _stateKey = picked.key;
      _clearDistrict();
    });
  }

  void _clearDistrict() {
    _pickedDistrict = null;
    _customDistrict = false;
    _districtText.clear();
  }

  Future<void> _pickDistrict() async {
    final picked = await _showSearchPicker<String>(
      context: context,
      title: 'District or county',
      hint: 'Search a district or county',
      items: [..._districts, _kOtherDistrict],
      labelOf: (district) => district == _kOtherDistrict
          ? 'Other (type it)'
          : _districtName(district),
      selected: _customDistrict ? _kOtherDistrict : _pickedDistrict,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _customDistrict = picked == _kOtherDistrict;
      if (_customDistrict) {
        _pickedDistrict = null;
      } else {
        _pickedDistrict = picked;
        _districtText.clear();
      }
    });
  }

  void _submit() {
    if (!_canSave) return;
    unawaited(Haptics.light());
    final district =
        (_customDistrict ? _districtText.text : (_pickedDistrict ?? '')).trim();
    Navigator.of(
      context,
    ).pop(_LeaderboardLocation(stateKey: _stateKey!, district: district));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheetColour = isDark
        ? MacroSnapTheme.surfaceDark
        : MacroSnapTheme.surfaceLight;
    final titleColour = isDark ? Colors.white : const Color(0xFF1A1A1A);
    final subtle = MacroSnapTheme.textTertiary(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = (MediaQuery.sizeOf(context).height * 0.88 - keyboard)
        .clamp(320.0, MediaQuery.sizeOf(context).height);

    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: sheetColour,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: MacroSnapTheme.borderSubtle(context),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Text(
                    'Join the leaderboard',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      color: titleColour,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Your name and weekly points appear on your district, '
                    'region and country boards. Nothing else is shared.',
                    style: TextStyle(fontSize: 12, height: 1.45, color: subtle),
                  ),
                  const SizedBox(height: 14),
                  _LocationField(
                    label: 'Country',
                    value: LeaderboardLocations.countryName(_country),
                    hint: 'Search your country',
                    icon: Icons.public_rounded,
                    onTap: _pickCountry,
                  ),
                  const SizedBox(height: 14),
                  _LocationField(
                    label: 'State or region',
                    value: _stateKey == null
                        ? null
                        : LeaderboardRemote.stateName(_stateKey!),
                    hint: 'Search your region',
                    icon: Icons.map_rounded,
                    onTap: _pickState,
                  ),
                  const SizedBox(height: 14),
                  _LocationField(
                    label: 'District or county',
                    value: _customDistrict
                        ? 'Other (type it)'
                        : _pickedDistrict == null
                        ? null
                        : _districtName(_pickedDistrict!),
                    hint: _stateKey == null
                        ? 'Select your state first'
                        : 'Search your district',
                    icon: Icons.location_on_rounded,
                    onTap: _stateKey == null ? null : _pickDistrict,
                  ),
                  if (_customDistrict) ...[
                    const SizedBox(height: 14),
                    TextField(
                      controller: _districtText,
                      textCapitalization: TextCapitalization.words,
                      maxLength: 40,
                      decoration: const InputDecoration(
                        labelText: 'District or city',
                        hintText: 'Enter a district or city',
                        counterText: '',
                      ),
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (_) => _submit(),
                    ),
                  ],
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _canSave ? _submit : null,
                      style: FilledButton.styleFrom(
                        backgroundColor: MacroSnapTheme.neonOrange,
                        foregroundColor: Colors.black,
                        disabledBackgroundColor: MacroSnapTheme.borderSubtle(
                          context,
                        ).withValues(alpha: 0.4),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Join leaderboard',
                        style: TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'You can leave any time; leaving removes your entry from '
                    "the current week's boards.",
                    style: TextStyle(fontSize: 10.5, color: subtle),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A read-only field that opens a searchable list. It is drawn like the sheet's
/// text fields so country, state and district read as one set of answers rather
/// than a mix of menus and boxes.
class _LocationField extends StatelessWidget {
  final String label;
  final String? value;
  final String hint;
  final IconData icon;
  final VoidCallback? onTap;

  const _LocationField({
    required this.label,
    required this.value,
    required this.hint,
    required this.icon,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColour = isDark ? Colors.white : const Color(0xFF1A1A1A);
    final subtle = MacroSnapTheme.textTertiary(context);
    final filled = (value ?? '').isNotEmpty;
    final enabled = onTap != null;
    // Drawn by hand instead of with [InputDecorator]. A read-only field with a
    // child and `isEmpty: true` put the decoration's own label inline, on top
    // of the value text: on the join sheet "State or UT" printed over "Choose
    // your state". A small label stacked above the value cannot collide at any
    // text scale, and it reads the same as the sheet's other fields.
    return Opacity(
      opacity: enabled ? 1 : 0.55,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            constraints: const BoxConstraints(minHeight: 58),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: MacroSnapTheme.borderSubtle(context)),
            ),
            child: Row(
              children: [
                Icon(icon, size: 18, color: subtle),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          height: 1.1,
                          letterSpacing: 0.2,
                          fontWeight: FontWeight.w700,
                          color: subtle,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        filled ? value! : hint,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.2,
                          fontWeight: filled
                              ? FontWeight.w700
                              : FontWeight.w400,
                          color: filled ? titleColour : subtle,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.search_rounded, size: 18, color: subtle),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens [items] under a search box and returns the picked one, or null when
/// the sheet is dismissed.
Future<T?> _showSearchPicker<T>({
  required BuildContext context,
  required String title,
  required String hint,
  required List<T> items,
  required String Function(T item) labelOf,
  T? selected,
  String? note,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black54,
    builder: (_) => _SearchPickerSheet<T>(
      title: title,
      hint: hint,
      items: items,
      labelOf: labelOf,
      selected: selected,
      note: note,
    ),
  );
}

/// A searchable list in a sheet. The query filters as it is typed; an empty
/// query shows everything, so the list is still browsable.
///
/// Searching matters most for districts: Uttar Pradesh has 75 of them, and a
/// dropdown of 75 rows is a scroll with no way to jump.
class _SearchPickerSheet<T> extends StatefulWidget {
  final String title;
  final String hint;
  final List<T> items;
  final String Function(T item) labelOf;
  final T? selected;
  final String? note;

  const _SearchPickerSheet({
    required this.title,
    required this.hint,
    required this.items,
    required this.labelOf,
    this.selected,
    this.note,
  });

  @override
  State<_SearchPickerSheet<T>> createState() => _SearchPickerSheetState<T>();
}

class _SearchPickerSheetState<T> extends State<_SearchPickerSheet<T>> {
  final TextEditingController _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark
        ? MacroSnapTheme.surfaceDark
        : MacroSnapTheme.surfaceLight;
    final titleColour = isDark ? Colors.white : const Color(0xFF1A1A1A);
    final subtle = MacroSnapTheme.textTertiary(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = (MediaQuery.sizeOf(context).height * 0.75 - keyboard)
        .clamp(260.0, MediaQuery.sizeOf(context).height);
    final matches = [
      for (final item in widget.items)
        if (matchesSearch(widget.labelOf(item), _query.text)) item,
    ];

    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(top: 10, bottom: 14),
                    decoration: BoxDecoration(
                      color: MacroSnapTheme.borderSubtle(context),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    widget.title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: titleColour,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
                  child: TextField(
                    controller: _query,
                    autofocus: true,
                    textInputAction: TextInputAction.search,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: widget.hint,
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      suffixIcon: _query.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () {
                                _query.clear();
                                setState(() {});
                              },
                            ),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
                if (widget.note != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 2, 20, 8),
                    child: Text(
                      widget.note!,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.4,
                        color: subtle,
                      ),
                    ),
                  ),
                Flexible(
                  child: matches.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                          child: Text(
                            'No match for "${_query.text.trim()}".',
                            style: TextStyle(fontSize: 12.5, color: subtle),
                          ),
                        )
                      : ListView.builder(
                          shrinkWrap: true,
                          padding: const EdgeInsets.only(bottom: 12),
                          itemCount: matches.length,
                          itemBuilder: (context, index) {
                            final item = matches[index];
                            final isSelected = item == widget.selected;
                            return ListTile(
                              dense: true,
                              title: Text(
                                widget.labelOf(item),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: isSelected
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                                  color: MacroSnapTheme.accentText(
                                    context,
                                    isSelected
                                        ? MacroSnapTheme.neonGreen
                                        : titleColour,
                                  ),
                                ),
                              ),
                              trailing: isSelected
                                  ? Icon(
                                      Icons.check_circle_rounded,
                                      size: 20,
                                      color: MacroSnapTheme.accentText(
                                        context,
                                        MacroSnapTheme.neonGreen,
                                      ),
                                    )
                                  : null,
                              onTap: () => Navigator.of(context).pop(item),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
