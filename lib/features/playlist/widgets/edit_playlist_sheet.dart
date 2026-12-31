import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../providers/playlist_validation.dart';

const Color _kDangerColor = Color(0xFFFF8A80);

/// Bottom sheet to edit a playlist's name and description or delete it with confirmation.
class EditPlaylistSheet extends StatefulWidget {
  const EditPlaylistSheet({
    super.key,
    required this.title,
    required this.description,
    required this.onSave,
    required this.onDelete,
  });

  final String title;
  final String description;
  final Future<void> Function(String title, String description) onSave;
  final Future<void> Function() onDelete;

  static Future<void> show(
    BuildContext context, {
    required String title,
    required String description,
    required Future<void> Function(String title, String description) onSave,
    required Future<void> Function() onDelete,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AoneColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => EditPlaylistSheet(
        title: title,
        description: description,
        onSave: onSave,
        onDelete: onDelete,
      ),
    );
  }

  @override
  State<EditPlaylistSheet> createState() => _EditPlaylistSheetState();
}

class _EditPlaylistSheetState extends State<EditPlaylistSheet> {
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  bool _titleError = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.title);
    _descriptionController = TextEditingController(text: widget.description);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final validTitle = validatePlaylistTitle(_titleController.text);
    if (validTitle == null) {
      setState(() => _titleError = true);
      return;
    }
    setState(() => _busy = true);
    final desc = normalizePlaylistDescription(_descriptionController.text);
    await widget.onSave(validTitle, desc);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AoneColors.card,
        title: Text('Delete "${widget.title}"?'),
        content: Text(
          'The playlist is removed. Its songs stay in your library and in other playlists.',
          style: Theme.of(dialogContext).textTheme.bodyMedium!.copyWith(color: AoneColors.dim),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel', style: TextStyle(color: AoneColors.dim)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete', style: TextStyle(color: _kDangerColor)),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      setState(() => _busy = true);
      Navigator.of(context).pop();
      await widget.onDelete();
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(0, 12, 0, bottomInset + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                TextButton(
                  onPressed: _busy ? null : () => Navigator.of(context).pop(),
                  child: const Text('Cancel', style: TextStyle(color: AoneColors.dim)),
                ),
                Expanded(
                  child: Text(
                    'Edit Details',
                    style: text.titleMedium,
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(width: 72),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            child: TextField(
              controller: _titleController,
              maxLength: kPlaylistTitleMax,
              style: text.titleMedium,
              cursorColor: Colors.white,
              onChanged: (_) {
                if (_titleError) setState(() => _titleError = false);
                setState(() {});
              },
              decoration: InputDecoration(
                counterText: '',
                filled: true,
                fillColor: AoneColors.raised,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                labelText: _titleError
                    ? 'GIVE YOUR PLAYLIST A TITLE'
                    : 'PLAYLIST TITLE ${_titleController.text.length}/$kPlaylistTitleMax',
                labelStyle: text.labelSmall!.copyWith(
                  color: _titleError ? _kDangerColor : AoneColors.dim,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            child: TextField(
              controller: _descriptionController,
              maxLength: kPlaylistDescriptionMax,
              minLines: 3,
              maxLines: 4,
              cursorColor: Colors.white,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                counterText: '',
                filled: true,
                fillColor: AoneColors.raised,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                labelText: 'DESCRIPTION ${_descriptionController.text.length}/$kPlaylistDescriptionMax',
                labelStyle: text.labelSmall!.copyWith(color: AoneColors.dim),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.black,
                ),
                onPressed: _busy ? null : _save,
                child: Text('SAVE CHANGES', style: text.labelLarge!.copyWith(color: Colors.black)),
              ),
            ),
          ),
          TextButton.icon(
            onPressed: _busy ? null : _confirmDelete,
            icon: const Icon(Icons.delete_outline_rounded, color: _kDangerColor, size: 18),
            label: Text(
              'Delete Playlist',
              style: text.labelLarge!.copyWith(color: _kDangerColor),
            ),
          ),
        ],
      ),
    );
  }
}
