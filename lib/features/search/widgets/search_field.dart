import 'package:material_ui/material_ui.dart';

import 'search_style.dart';

/// The rounded search box, as in the Kotlin app.
class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.controller,
    required this.onSubmitted,
    required this.onClear,
  });

  final TextEditingController controller;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onClear;

  static const _radius = BorderRadius.all(Radius.circular(28));

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        borderRadius: _radius,
        boxShadow: [BoxShadow(color: Color(0x59000000), offset: Offset(0, 8), blurRadius: 24)],
      ),
      // On top of the fill, as in the Kotlin app (a normal decoration would be hidden under it).
      foregroundDecoration: BoxDecoration(
        borderRadius: _radius,
        border: Border.all(color: const Color(0x4D444748)),
      ),
      // Rebuilds as you type, so the clear button shows only while there is text.
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => TextField(
          controller: controller,
          textInputAction: TextInputAction.search,
          onSubmitted: onSubmitted,
          cursorColor: Colors.white,
          style: SearchStyle.bodyLarge,
          decoration: InputDecoration(
            filled: true,
            fillColor: SearchStyle.raised,
            hintText: 'Song name or YouTube link',
            hintStyle: SearchStyle.bodyLarge.copyWith(color: SearchStyle.faint),
            prefixIcon: const Icon(Icons.search_rounded, color: SearchStyle.dim),
            suffixIcon: controller.text.isEmpty
                ? null
                : IconButton(
                    onPressed: onClear,
                    tooltip: 'Clear',
                    icon: const Icon(Icons.close_rounded, color: SearchStyle.dim),
                  ),
            border: const OutlineInputBorder(borderRadius: _radius, borderSide: BorderSide.none),
            contentPadding: const EdgeInsets.symmetric(vertical: 18),
          ),
        ),
      ),
    );
  }
}
