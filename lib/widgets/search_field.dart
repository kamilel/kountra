import 'package:flutter/material.dart';

import 'package:production_tracker/theme/app_theme.dart';

/// A light grey pill search box with a clear (x) button once something is typed.
///
/// Here it filters a list that is already loaded, so results update on every
/// letter. When search later queries the server, a short delay ("debounce")
/// will be added so the server isn't asked on every keystroke.
class SearchField extends StatelessWidget {
  const SearchField({super.key, required this.controller, required this.hint, this.autofocus = false});

  final TextEditingController controller;
  final String hint;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: BorderSide(color: color, width: 1.5),
        );
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) => TextField(
        controller: controller,
        autofocus: autofocus,
        textInputAction: TextInputAction.search,
        style: AppText.body,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: AppText.body.copyWith(color: AppColors.muted),
          filled: true,
          fillColor: AppColors.fieldFill, // light grey pill on the white screen
          prefixIcon: const Icon(Icons.search, color: AppColors.muted),
          suffixIcon: value.text.isEmpty
              ? null
              : IconButton(icon: const Icon(Icons.close, color: AppColors.dark), onPressed: controller.clear),
          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          border: border(Colors.transparent),
          enabledBorder: border(Colors.transparent),
          focusedBorder: border(AppColors.accent),
        ),
      ),
    );
  }
}

/// True if [name] contains [query], ignoring upper/lower case.
/// Case- and accent-insensitive "contains": "suk" finds "Šukė",
/// "pagalve" finds "Pagalvė".
bool matchesQuery(String name, String query) => _fold(name).contains(_fold(query.trim()));

const _accents = {
  'ą': 'a', 'č': 'c', 'ę': 'e', 'ė': 'e', 'į': 'i', 'š': 's', 'ų': 'u', 'ū': 'u', 'ž': 'z', //
  'é': 'e', 'è': 'e', 'á': 'a', 'à': 'a', 'ö': 'o', 'ü': 'u', 'ä': 'a',
};

String _fold(String s) => s.toLowerCase().split('').map((c) => _accents[c] ?? c).join();
