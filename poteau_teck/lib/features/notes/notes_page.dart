import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/date_utils.dart';
import '../../data/models/company_settings.dart';
import '../../data/models/enums.dart';
import '../../data/models/note.dart';
import '../../providers/app_providers.dart';
import '../../widgets/adaptive_grid.dart';
import '../../widgets/app_dialogs.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/page_frame.dart';
import '../../widgets/section_card.dart';
import '../../widgets/status_chip.dart';

class NotesPage extends ConsumerStatefulWidget {
  const NotesPage({super.key});

  @override
  ConsumerState<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends ConsumerState<NotesPage> {
  final TextEditingController _composer = TextEditingController();
  final FocusNode _focus = FocusNode();
  bool _saving = false;

  @override
  void dispose() {
    _composer.dispose();
    _focus.dispose();
    super.dispose();
  }

  String _authorName() {
    final CompanySettings settings = ref.read(settingsProvider);
    final AuthState auth = ref.read(authProvider);
    final UserRole role = auth.user?.role ?? UserRole.employee;
    return auth.user?.resolveDisplayName(settings) ??
        (role.isOwner
            ? settings.ownerDisplayName
            : settings.employeeDisplayName);
  }

  Future<void> _add() async {
    final String text = _composer.text.trim();
    if (text.isEmpty || _saving) return;

    setState(() => _saving = true);
    final UserRole role =
        ref.read(authProvider).user?.role ?? UserRole.employee;
    final Note note = Note(
      id: const Uuid().v4(),
      text: text,
      author: _authorName(),
      authorRole: role,
      createdAt: DateTime.now(),
    );

    try {
      await ref.read(noteRepositoryProvider).save(note);
      if (!mounted) return;
      _composer.clear();
      _focus.unfocus();
      setState(() => _saving = false);
      showAppSnackBar(context, 'Note ajoutée.', isSuccess: true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnackBar(
        context,
        'Impossible d\'enregistrer la note.',
        isError: true,
      );
    }
  }

  Future<void> _delete(Note note) async {
    final UserRole role =
        ref.read(authProvider).user?.role ?? UserRole.employee;
    if (!role.isOwner && note.author != _authorName()) {
      showAppSnackBar(
        context,
        'Seul le propriétaire ou l\'auteur peut supprimer cette note.',
        isError: true,
      );
      return;
    }

    final bool confirmed = await showConfirmDialog(
      context,
      title: 'Supprimer la note ?',
      message: 'Cette note sera définitivement supprimée.',
      confirmLabel: 'Supprimer',
      danger: true,
      icon: Icons.delete_outline_rounded,
    );
    if (!confirmed || !mounted) return;

    await ref.read(noteRepositoryProvider).delete(note.id);
    if (!mounted) return;
    showAppSnackBar(context, 'Note supprimée.', isSuccess: true);
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    final List<Note> notes = ref.watch(notesProvider);
    final UserRole role =
        ref.watch(authProvider).user?.role ?? UserRole.employee;

    return PageFrame(
      maxWidth: 1180,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
        children: <Widget>[
          SectionCard(
            title: 'Nouvelle note',
            subtitle: 'Une idée, un rappel, une remarque de chantier.',
            leading: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: palette.primaryTint,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.edit_note_rounded,
                size: 21,
                color: palette.onPrimaryTint,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                TextField(
                  controller: _composer,
                  focusNode: _focus,
                  minLines: 2,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText: 'Écrire une note…',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Signée ${_authorName()} · ${AppDate.format(DateTime.now())}',
                        style: context.texts.bodySmall?.copyWith(
                          color: palette.muted,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: _saving ? null : _add,
                      icon: _saving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Ajouter'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 44),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Text(
                'Notes récentes',
                style: context.texts.labelMedium?.copyWith(
                  color: palette.muted,
                  fontSize: 12.5,
                ),
              ),
              const SizedBox(width: 6),
              StatusChip(
                label: '${notes.length}',
                tone: AppChipTone.neutral,
                dense: true,
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (notes.isEmpty)
            SectionCard(
              child: EmptyState(
                icon: Icons.sticky_note_2_outlined,
                title: 'Aucune note',
                message:
                    'Écrivez votre première note ici. Elle sera datée et signée.',
                compact: true,
              ),
            )
          else
            AdaptiveGrid(
              minItemWidth: 370,
              maxColumns: 2,
              spacing: 9,
              children: <Widget>[
                for (final Note note in notes)
                  _NoteCard(
                    note: note,
                    canDelete: role.isOwner || note.author == _authorName(),
                    onDelete: () => _delete(note),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({
    required this.note,
    required this.canDelete,
    required this.onDelete,
  });

  final Note note;
  final bool canDelete;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Text(
                  note.text,
                  style: context.texts.bodyMedium?.copyWith(height: 1.5),
                ),
              ),
              if (canDelete)
                IconButton(
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline_rounded),
                  iconSize: 18,
                  visualDensity: VisualDensity.compact,
                  color: palette.muted,
                  tooltip: 'Supprimer',
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: palette.primaryTint,
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: Text(
                  note.authorRole.initial,
                  style: context.texts.labelSmall?.copyWith(
                    color: palette.onPrimaryTint,
                    fontSize: 10,
                  ),
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  '${note.author} · ${note.authorRole.label} · '
                  '${AppDate.dateTime(note.createdAt)}',
                  style: context.texts.bodySmall?.copyWith(
                    color: palette.muted,
                    fontSize: 10.8,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
