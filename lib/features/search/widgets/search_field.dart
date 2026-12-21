import 'package:material_ui/material_ui.dart';

import '../../../core/theme/aone_style.dart';

/// The rounded search box, as in the Kotlin app.
class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.controller,
    required this.onSubmitted,
    required this.onClear,
    this.onChanged,
  });

  final TextEditingController controller;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onClear;
  final ValueChanged<String>? onChanged;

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
          onChanged: onChanged,
          cursorColor: Colors.white,
          style: AoneStyle.bodyLarge,
          decoration: InputDecoration(
            filled: true,
            fillColor: AoneStyle.raised,
            hintText: 'Song name or YouTube link',
            hintStyle: AoneStyle.bodyLarge.copyWith(color: AoneStyle.faint),
            prefixIcon: const Icon(Icons.search_rounded, color: AoneStyle.dim),
            suffixIcon: controller.text.isEmpty
                ? null
                : IconButton(
                    onPressed: onClear,
                    tooltip: 'Clear',
                    icon: const Icon(Icons.close_rounded, color: AoneStyle.dim),
                  ),
            border: const OutlineInputBorder(borderRadius: _radius, borderSide: BorderSide.none),
            contentPadding: const EdgeInsets.symmetric(vertical: 18),
          ),
        ),
      ),
    );
  }
}
