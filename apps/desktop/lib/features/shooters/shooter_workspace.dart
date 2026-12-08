part of 'shooter_controls.dart';

class _ShooterWorkspace extends ConsumerStatefulWidget {
  const _ShooterWorkspace({
    required this.model,
    required this.openPending,
    required this.onWatch,
    required this.onPause,
    required this.onLoadCover,
    required this.onExport,
    required this.onRerun,
  });

  final ShooterGrouping model;
  final bool openPending;
  final ValueChanged<JsonMap> onWatch;
  final Future<void> Function() onPause;
  final Future<String?> Function(String, int)? onLoadCover;
  final ValueChanged<String?> onExport;
  final VoidCallback? onRerun;

  @override
  ConsumerState<_ShooterWorkspace> createState() => _ShooterWorkspaceState();
}

class _ShooterWorkspaceState extends ConsumerState<_ShooterWorkspace> {
  late JsonMap _current =
      (widget.openPending ? null : widget.model.groups.firstOrNull) ??
      {'id': null};
  String? get _currentId => _current['id'] as String?;
  final _picks = <String>{};
  final _groupScroll = ScrollController();
  final _targetListFocus = FocusNode(canRequestFocus: false);
  final _moveFocus = FocusNode();
  final _clipOffsets = PageStorageBucket();
  final _nameController = TextEditingController();
  bool _selecting = false;
  bool _choosing = false;
  bool _renaming = false;
  JsonMap? _target;
  String? _notice;
  bool _canUndoMove = false;

  @override
  void dispose() {
    _groupScroll.dispose();
    _targetListFocus.dispose();
    _moveFocus.dispose();
    _nameController.dispose();
    super.dispose();
  }

  String _groupName(JsonMap group) => group['id'] == null
      ? shooterStrings(context).shooterPending
      : shooterName(context, group);

  void _chooseGroup(JsonMap group) {
    if (_choosing) {
      setState(() => _target = group);
    } else if (group['id'] != _currentId) {
      setState(() {
        _current = group;
        _renaming = false;
        _selecting = false;
        _picks.clear();
      });
    }
  }

  Future<void> _rename(ShooterGrouping model) async {
    final name = _nameController.text.trim();
    if (name.isEmpty || !model.editable) return;
    await model.edit({'op': 'rename', 'shooter_id': _currentId, 'name': name});
    if (!mounted || model.error != null) return;
    setState(() {
      _current = {..._current, 'name': name, 'anonymous': false};
      _renaming = false;
      _notice = null;
      _canUndoMove = false;
    });
  }

  void _cancelRename() => setState(() => _renaming = false);

  void _beginChoosingTarget() {
    setState(() {
      _renaming = false;
      _choosing = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_choosing || !_groupScroll.hasClients) return;
      // The list also builds cached rows outside the viewport. Focus one the
      // user can already see so switching modes does not move either pane.
      final position = _groupScroll.position;
      for (final node in _targetListFocus.traversalDescendants) {
        final target = node.context?.findRenderObject();
        if (target is! RenderBox || !target.hasSize) continue;
        final viewport = RenderAbstractViewport.maybeOf(target);
        if (viewport == null) continue;
        final top = viewport.getOffsetToReveal(target, 0).offset;
        if (top >= position.pixels - .5 &&
            top + target.size.height <=
                position.pixels + position.viewportDimension + .5) {
          node.requestFocus();
          break;
        }
      }
    });
  }

  Future<void> _move(ShooterGrouping model, Set<String> currentIds) async {
    final target = _target;
    final ids = _picks.where(currentIds.contains).toList();
    if (!model.editable || target == null || ids.isEmpty) return;
    final name = _groupName(target);
    await model.edit({
      'op': 'assign',
      'candidate_ids': ids,
      if (target['id'] == _newPerson)
        'name': target['name']
      else
        'shooter_id': target['id'],
    });
    if (!mounted || model.error != null) return;
    setState(() {
      _picks.clear();
      _selecting = false;
      _choosing = false;
      _target = null;
      _notice = shooterStrings(context).shooterWorkspaceMoved(ids.length, name);
      _canUndoMove = true;
    });
  }

  Future<void> _undo(ShooterGrouping model) async {
    if (!model.editable || model.data['can_undo'] != true) return;
    await model.edit({'op': 'undo'});
    if (!mounted || model.error != null) return;
    setState(() {
      _notice = shooterStrings(context).shooterWorkspaceUndone;
      _canUndoMove = false;
    });
  }

  Future<void> _confirmSuggestion(
    _WorkspaceClip clip,
    ShooterGrouping model,
    JsonMap person,
  ) async {
    if (!model.editable) return;
    await model.assignClip(clip.id, person['id'] as String);
    if (!mounted || model.error != null) return;
    setState(() {
      _notice = shooterStrings(
        context,
      ).shooterWorkspaceMoved(1, shooterName(context, person));
      _canUndoMove = true;
    });
  }

  static const _newPerson = '__new_person__';

  Future<void> _chooseNewPerson() async {
    final name = await _name(context, shooterStrings(context).shooterNew);
    if (mounted && name != null && _choosing) {
      setState(() => _target = {'id': _newPerson, 'name': name});
    }
  }

  Future<void> _preview(_WorkspaceClip clip, ShooterGrouping model) async {
    await widget.onPause();
    if (!mounted) return;
    final canSaveReference =
        clip.crop != null &&
        clip.usableReference &&
        clip.assignment?['source'] == 'manual' &&
        model.members.any((p) => p['id'] == clip.assignment?['shooter_id']);
    final result = await showDialog<_PreviewAction>(
      context: context,
      builder: (_) => _ShooterClipPreview(
        clip: clip,
        canSaveReference: canSaveReference && model.editable,
        canMarkReference: model.editable,
        canConfirm:
            clip.assignment?['can_confirm_reference'] == true && model.editable,
      ),
    );
    if (!mounted) return;
    switch (result) {
      case _PreviewAction.watchOriginal:
        Navigator.pop(context);
        widget.onWatch(clip.candidate);
        return;
      case _PreviewAction.confirmShooter:
        await model.assignClip(
          clip.id,
          clip.assignment!['shooter_id'] as String,
        );
      case _PreviewAction.toggleReference:
        await model.edit({
          'op': 'reject_reference',
          'candidate_id': clip.id,
          'rejected': !clip.referenceRejected,
        });
      case _PreviewAction.saveReference:
        await model.edit({'op': 'save_reference', 'candidate_id': clip.id});
      case null:
        return;
    }
    if (mounted && model.error == null) {
      setState(() {
        _notice = null;
        _canUndoMove = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final model = ref.watch(shooterGroupingProvider);
    final s = shooterStrings(context);
    if (!identical(model, widget.model)) {
      return AlertDialog(
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(s.shooterClose),
          ),
        ],
      );
    }

    final project = ref.watch(projectProvider);
    final videos = project.videos.isEmpty
        ? [if (project.video != null) project.video!]
        : project.videos;
    final videoById = {for (final video in videos) video['id']: video};
    final videoOrder = {
      for (final (index, video) in videos.indexed) video['id']: index + 1,
    };
    final assignments = {
      for (final row in model.assignments) row['candidate_id']: row,
    };
    final grouped = <String?, List<_WorkspaceClip>>{};
    for (final candidate in project.candidates.where(shooterEligible)) {
      final assignment = assignments[candidate['id']];
      final videoId = candidate['video_id'] ?? project.video?['id'];
      final clip = _WorkspaceClip(
        candidate,
        assignment,
        videoById[videoId],
        videoOrder[videoId] ?? (candidate['segment'] as num?)?.toInt() ?? 1,
      );
      (grouped[assignment?['shooter_id'] as String?] ??= []).add(clip);
    }
    final groups = {
      null: <String, dynamic>{'id': null},
      for (final group in model.groups) group['id'] as String?: group,
    };
    // A group can disappear from the snapshot when its last clip moves away.
    // Keep the current group on screen until the user picks another one.
    if (_currentId != null) groups.putIfAbsent(_currentId, () => _current);
    if (_choosing) {
      for (final member in model.members) {
        groups.putIfAbsent(member['id'] as String, () => member);
      }
    }
    final current = groups[_currentId]!;
    final clips = (grouped[_currentId] ?? [])
      ..sort((a, b) {
        final source = a.sourceNumber.compareTo(b.sourceNumber);
        if (source != 0) return source;
        final time = a.eventMs.compareTo(b.eventMs);
        return time == 0 ? a.id.compareTo(b.id) : time;
      });
    final currentIds = {for (final clip in clips) clip.id};
    final count = _picks.where(currentIds.contains).length;
    final c = AppColors.of(context);
    final style = shooterActionStyle(
      context,
      padding: const EdgeInsets.symmetric(horizontal: 10),
    );
    final enabled = model.editable;

    final dialog = Dialog(
      insetPadding: const EdgeInsets.all(14),
      backgroundColor: c.background,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CsRadius.md),
        side: BorderSide(color: c.borderStrong),
      ),
      constraints: const BoxConstraints(maxWidth: 1220, maxHeight: 760),
      child: LayoutBuilder(
        builder: (context, bounds) {
          final compact = bounds.maxWidth < 650;
          final sidebarWidth = (bounds.maxWidth * .21).clamp(108.0, 242.0);
          return Column(
            children: [
              _WorkspaceHeader(
                model: model,
                project: project,
                onMenu: (action) => _menu(action, model, current, clips),
                choosing: _choosing,
                currentId: _currentId,
                canRerun: widget.onRerun != null,
              ),
              if (model.needsReload)
                ListTile(
                  dense: true,
                  title: Text(s.shooterReadFailed),
                  subtitle: model.error == null
                      ? null
                      : Text(context.bheText('${model.error}')),
                  trailing: TextButton(
                    onPressed: model.busy ? null : model.reload,
                    child: Text(s.shooterReload),
                  ),
                ),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: sidebarWidth,
                      child: ColoredBox(
                        color: c.surface,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(14, 12, 8, 8),
                              child: Text(
                                _choosing
                                    ? s.shooterWorkspaceTarget
                                    : s.shooterWorkspaceGroups,
                                style: Theme.of(context).textTheme.labelLarge
                                    ?.copyWith(
                                      color: _choosing ? c.orange : null,
                                      fontWeight: _choosing
                                          ? FontWeight.w700
                                          : null,
                                    ),
                              ),
                            ),
                            Expanded(
                              child: Focus(
                                focusNode: _targetListFocus,
                                child: Scrollbar(
                                  controller: _groupScroll,
                                  thumbVisibility: true,
                                  child: ListView(
                                    key: const Key('shooter-workspace-groups'),
                                    controller: _groupScroll,
                                    padding: const EdgeInsets.fromLTRB(
                                      7,
                                      0,
                                      9,
                                      8,
                                    ),
                                    children: [
                                      for (final group in groups.values)
                                        _groupRow(
                                          group,
                                          grouped[group['id']] ?? [],
                                          enabled,
                                          compact,
                                        ),
                                      if (_choosing)
                                        TextButton.icon(
                                          onPressed: enabled
                                              ? _chooseNewPerson
                                              : null,
                                          icon: const Icon(
                                            Icons.person_add_alt_outlined,
                                            size: 16,
                                          ),
                                          label: Text(
                                            s.shooterNew,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          style: style,
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    VerticalDivider(width: 1, color: c.borderStrong),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            child: _groupHeader(
                              model,
                              current,
                              clips.length,
                              style,
                              compact,
                            ),
                          ),
                          Divider(height: 1, color: c.border),
                          Expanded(
                            child: PageStorage(
                              bucket: _clipOffsets,
                              child: _clipGrid(model, clips),
                            ),
                          ),
                          if (_selecting || _notice != null)
                            _footer(model, count, currentIds, style),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
    return CallbackShortcuts(
      bindings: {
        if (_renaming && !model.busy)
          const SingleActivator(LogicalKeyboardKey.escape): _cancelRename,
      },
      child: dialog,
    );
  }

  Widget _groupRow(
    JsonMap group,
    List<_WorkspaceClip> clips,
    bool enabled,
    bool compact,
  ) {
    final s = shooterStrings(context);
    final c = AppColors.of(context);
    final id = group['id'];
    final current = id == _currentId;
    final target = _choosing && _target != null && _target!['id'] == id;
    final canTarget = _choosing && enabled && !current;
    final picture = id == null
        ? null
        : clips
                  .where((clip) => clip.usableReference)
                  .map((clip) => clip.crop)
                  .whereType<String>()
                  .firstOrNull ??
              group['reference_path'] as String?;
    final avatar = Icon(
      id == null ? Icons.person_search_outlined : Icons.person_outline,
      size: 16,
    );
    final row = Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Semantics(
        selected: _choosing ? target : current,
        child: TextButton(
          key: Key('shooter-workspace-group-${id ?? 'pending'}'),
          style:
              shooterActionStyle(
                context,
                padding: const EdgeInsets.symmetric(horizontal: 7),
              ).copyWith(
                foregroundColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.disabled)
                      ? c.textSecondary
                      : c.textPrimary,
                ),
                minimumSize: WidgetStatePropertyAll(Size(0, compact ? 40 : 48)),
                backgroundColor: WidgetStatePropertyAll(
                  current || target
                      ? c.orange.withValues(alpha: .11)
                      : Colors.transparent,
                ),
                side: WidgetStatePropertyAll(
                  BorderSide(
                    color: target
                        ? c.orange
                        : current
                        ? c.orange.withValues(alpha: .55)
                        : Colors.transparent,
                  ),
                ),
              ),
          onPressed: _choosing && (current || !enabled)
              ? null
              : () => _chooseGroup(group),
          child: Row(
            children: [
              if (canTarget) ...[
                SizedBox.square(
                  dimension: 25,
                  child: Icon(
                    target ? Icons.check_circle : Icons.radio_button_unchecked,
                    color: target ? c.orange : c.textSecondary,
                    size: 16,
                  ),
                ),
                const SizedBox(width: 7),
              ] else if (!compact) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: ColoredBox(
                    color: c.surface3,
                    child: SizedBox.square(
                      dimension: 40,
                      child: picture == null
                          ? avatar
                          : Image.file(
                              File(picture),
                              cacheWidth: 120,
                              fit: BoxFit.cover,
                              alignment: const Alignment(0, -.35),
                              errorBuilder: (_, _, _) => avatar,
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 7),
              ],
              Expanded(
                child: Text(
                  _groupName(group),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                compact ? '${clips.length}' : s.shooterClips(clips.length),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
    return CallbackShortcuts(
      bindings: {
        if (target && enabled)
          const SingleActivator(LogicalKeyboardKey.tab):
              _moveFocus.requestFocus,
      },
      child: row,
    );
  }

  Widget _groupHeader(
    ShooterGrouping model,
    JsonMap current,
    int count,
    ButtonStyle style,
    bool compact,
  ) {
    final s = shooterStrings(context);
    if (_renaming) {
      return Row(
        children: [
          Flexible(
            child: TextField(
              key: const Key('shooter-workspace-name'),
              autofocus: true,
              controller: _nameController,
              enabled: !model.busy,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _rename(model),
              decoration: InputDecoration(
                labelText: s.shooterName,
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: 6),
          TextButton(
            style: style,
            onPressed: model.editable && _nameController.text.trim().isNotEmpty
                ? () => _rename(model)
                : null,
            child: Text(s.save),
          ),
          IconButton(
            tooltip: s.shooterCancel,
            onPressed: model.busy ? null : _cancelRename,
            icon: const Icon(Icons.close, size: 18),
          ),
        ],
      );
    }
    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: Text(
                  _groupName(current),
                  style: Theme.of(context).textTheme.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                s.shooterClips(count),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (_currentId != null && !_choosing)
                IconButton(
                  key: const Key('shooter-workspace-rename'),
                  tooltip: s.shooterRename,
                  onPressed: !model.editable
                      ? null
                      : () => setState(() {
                          _nameController.text = _groupName(current);
                          _nameController.selection = TextSelection(
                            baseOffset: 0,
                            extentOffset: _nameController.text.length,
                          );
                          _renaming = true;
                        }),
                  icon: const Icon(Icons.edit_outlined, size: 17),
                ),
            ],
          ),
        ),
        OutlinedButton(
          key: const Key('shooter-workspace-select'),
          style: style.copyWith(
            side: WidgetStatePropertyAll(
              BorderSide(color: AppColors.of(context).borderStrong),
            ),
          ),
          onPressed: _choosing || !_selecting && (count == 0 || !model.editable)
              ? null
              : () => setState(() {
                  _selecting = !_selecting;
                  if (!_selecting) _picks.clear();
                }),
          child: Text(
            _selecting ? s.shooterDone : s.shooterWorkspaceSelect,
            style: compact ? const TextStyle(fontSize: 12) : null,
          ),
        ),
      ],
    );
  }

  Widget _clipGrid(ShooterGrouping model, List<_WorkspaceClip> clips) {
    final s = shooterStrings(context);
    final showSuggestions = !_selecting && _currentId == null;
    final firstSuggestion = showSuggestions
        ? clips.where((clip) => clip.suggestions.isNotEmpty).firstOrNull
        : null;
    final sections = <int, List<_WorkspaceClip>>{};
    for (final clip in clips) {
      (sections[clip.sourceNumber] ??= []).add(clip);
    }
    return LayoutBuilder(
      builder: (context, bounds) {
        final c = AppColors.of(context);
        final width = bounds.maxWidth;
        final columns = width >= 930
            ? 4
            : width >= 460
            ? 3
            : width >= 240
            ? 2
            : 1;
        final inset = width < 460 ? 8.0 : 14.0;
        const gap = 8.0;
        final tileWidth = (width - 2 * inset - (columns - 1) * gap) / columns;
        return CustomScrollView(
          key: PageStorageKey('shooter-workspace-clips-$_currentId'),
          primary: false,
          scrollCacheExtent: const ScrollCacheExtent.pixels(0),
          slivers: [
            if (clips.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    s.shooterWorkspaceEmpty,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ),
            for (final section in sections.values)
              SliverMainAxisGroup(
                slivers: [
                  PinnedHeaderSliver(
                    child: ColoredBox(
                      color: c.background,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(inset, 8, inset, 7),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                section.first.sourceLabel(s),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.labelLarge,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              s.shooterClips(section.length),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(inset, 0, inset, 10),
                    sliver: SliverGrid.builder(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        crossAxisSpacing: gap,
                        mainAxisSpacing: gap,
                        mainAxisExtent:
                            tileWidth * 9 / 16 +
                            30 +
                            (firstSuggestion == null
                                ? 0
                                : _WorkspaceCard.suggestionHeight),
                      ),
                      itemCount: section.length,
                      itemBuilder: (_, i) {
                        final clip = section[i];
                        return _WorkspaceCard(
                          key: ValueKey(clip.id),
                          clip: clip,
                          selecting: _selecting,
                          picked: _picks.contains(clip.id),
                          suggestions: showSuggestions
                              ? clip.suggestions
                              : const [],
                          reserveSuggestions: firstSuggestion != null,
                          autofocusSuggestion: identical(clip, firstSuggestion),
                          onConfirm: model.editable
                              ? (person) =>
                                    _confirmSuggestion(clip, model, person)
                              : null,
                          onLoadCover: widget.onLoadCover,
                          onPressed: !_selecting
                              ? () => _preview(clip, model)
                              : !model.editable
                              ? null
                              : () => setState(() {
                                  if (!_picks.remove(clip.id)) {
                                    _picks.add(clip.id);
                                  }
                                  if (_picks.isEmpty) {
                                    _choosing = false;
                                    _target = null;
                                  }
                                }),
                        );
                      },
                    ),
                  ),
                ],
              ),
          ],
        );
      },
    );
  }

  Widget _footer(
    ShooterGrouping model,
    int count,
    Set<String> ids,
    ButtonStyle style,
  ) {
    final s = shooterStrings(context);
    final c = AppColors.of(context);
    final target = _target;
    final status = !_selecting
        ? _notice!
        : _choosing
        ? target == null
              ? s.shooterWorkspacePickTarget
              : s.shooterWorkspaceDestination(count, _groupName(target))
        : s.shooterWorkspaceSelected(count);
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.borderStrong)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Row(
                children: [
                  if (_choosing) ...[
                    Icon(Icons.arrow_back, color: c.orange, size: 18),
                    const SizedBox(width: 7),
                  ],
                  Expanded(
                    child: Text(
                      status,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: _choosing ? c.orange : null,
                        fontWeight: _choosing ? FontWeight.w700 : null,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_choosing)
            TextButton(
              key: const Key('shooter-workspace-cancel-target'),
              style: style,
              onPressed: model.busy
                  ? null
                  : () => setState(() {
                      _choosing = false;
                      _target = null;
                    }),
              child: Text(s.shooterCancel),
            ),
          if (_selecting)
            FilledButton(
              key: const Key('shooter-move'),
              focusNode: _moveFocus,
              style: shooterActionStyle(
                context,
                filled: true,
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              onPressed:
                  count == 0 || !model.editable || _choosing && target == null
                  ? null
                  : () {
                      if (_choosing) {
                        unawaited(_move(model, ids));
                      } else {
                        _beginChoosingTarget();
                      }
                    },
              child: Text(
                _choosing
                    ? s.shooterWorkspaceConfirm
                    : s.shooterWorkspaceChange,
              ),
            )
          else if (_canUndoMove && model.data['can_undo'] == true)
            TextButton(
              key: const Key('shooter-workspace-undo'),
              style: style,
              onPressed: model.editable ? () => _undo(model) : null,
              child: Text(s.shooterUndo),
            ),
        ],
      ),
    );
  }

  Future<void> _menu(
    String action,
    ShooterGrouping model,
    JsonMap current,
    List<_WorkspaceClip> clips,
  ) async {
    if (!model.editable) return;
    switch (action) {
      case 'export-group':
      case 'export-all':
        Navigator.pop(context);
        widget.onExport(action == 'export-all' ? null : _currentId);
      case 'rerun':
        if (!await _confirmShooterRerun(context) ||
            !mounted ||
            !identical(ref.read(shooterGroupingProvider), model) ||
            !model.editable) {
          return;
        }
        Navigator.pop(context);
        widget.onRerun?.call();
      case 'undo':
        await _undo(model);
      case 'merge':
        final reference = clips
            .where((clip) => clip.crop != null && clip.usableReference)
            .firstOrNull;
        final changed = await _assign(
          context,
          model,
          {'group_id': current['id']},
          reference: reference?.assignment,
          referenceLabel: _shotLabel(_groupName(current), reference?.candidate),
          watchReference: reference == null
              ? null
              : () => _preview(reference, model),
        );
        if (mounted && changed) {
          setState(() {
            _notice = null;
            _canUndoMove = false;
            _picks.clear();
          });
        }
    }
  }
}

class _WorkspaceHeader extends StatelessWidget {
  const _WorkspaceHeader({
    required this.model,
    required this.project,
    required this.onMenu,
    required this.choosing,
    required this.currentId,
    required this.canRerun,
  });

  final ShooterGrouping model;
  final ProjectState project;
  final ValueChanged<String> onMenu;
  final bool choosing;
  final String? currentId;
  final bool canRerun;

  @override
  Widget build(BuildContext context) {
    final s = shooterStrings(context);
    final c = AppColors.of(context);
    final current = model.groups.where((g) => g['id'] == currentId).firstOrNull;
    final projectName =
        (project.recentProjects
                    .where((row) => row['project_root'] == model.root)
                    .firstOrNull?['name'] ??
                project.video?['project_nameController'])
            as String?;
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(bottom: BorderSide(color: c.borderStrong)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              s.shooterWorkspaceTitle,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          if (projectName != null)
            Flexible(
              child: Text(
                projectName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          PopupMenuButton<String>(
            key: const Key('shooter-workspace-more'),
            tooltip: s.shooterOptions,
            enabled: model.editable && !choosing,
            onSelected: onMenu,
            itemBuilder: (_) => [
              if (current != null)
                PopupMenuItem(
                  value: 'merge',
                  child: Text(
                    current['anonymous'] == true && model.members.isNotEmpty
                        ? s.shooterRosterPerson
                        : s.shooterMerge,
                  ),
                ),
              if (current != null)
                PopupMenuItem(
                  value: 'export-group',
                  child: Text(s.shooterWorkspaceExportGroup),
                ),
              if (model.groups.isNotEmpty)
                PopupMenuItem(
                  value: 'export-all',
                  child: Text(s.shooterExport),
                ),
              if (canRerun)
                PopupMenuItem(
                  key: const Key('shooter-rerun'),
                  value: 'rerun',
                  child: Text(s.shooterRerun),
                ),
              if (model.data['can_undo'] == true)
                PopupMenuItem(value: 'undo', child: Text(s.shooterUndo)),
            ],
            icon: const Icon(Icons.more_horiz, size: 20),
          ),
          IconButton(
            key: const Key('shooter-workspace-close'),
            tooltip: s.shooterClose,
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close, size: 19),
          ),
        ],
      ),
    );
  }
}

class _WorkspaceClip {
  const _WorkspaceClip(
    this.candidate,
    this.assignment,
    this.video,
    this.sourceNumber,
  );

  final JsonMap candidate;
  final JsonMap? assignment;
  final JsonMap? video;
  final int sourceNumber;

  String get id => candidate['id'] as String;
  int get startMs =>
      ((candidate['review_start_ms'] ?? candidate['default_start_ms']) as num?)
          ?.toInt() ??
      0;
  int get eventMs => (candidate['event_time_ms'] as num?)?.toInt() ?? startMs;
  int get endMs =>
      ((candidate['review_end_ms'] ?? candidate['default_end_ms']) as num?)
          ?.toInt() ??
      eventMs + 1000;
  String? get sourcePath => video?['source_path'] as String?;
  bool get hasSource =>
      sourcePath?.isNotEmpty == true && video?['source_exists'] != false;
  String? get crop => assignment?['preview_path'] as String?;
  String? get fullCover => candidate['preview_path'] as String?;
  String? get cover => crop ?? fullCover;
  bool get referenceRejected => assignment?['reference_rejected'] == true;
  bool get usableReference =>
      !referenceRejected && assignment?['multiple_people'] != true;
  List<JsonMap> get suggestions => shooterRows(assignment?['suggestions']);
  String get time => _clipTime(candidate) ?? '0:00';

  String sourceLabel(BheLocalizations s) {
    final path = sourcePath;
    final numbered = s.shooterWorkspaceVideo(sourceNumber);
    return path == null || path.isEmpty
        ? numbered
        : '$numbered · ${path.split(RegExp(r'[/\\]')).last}';
  }
}

class _WorkspaceCard extends StatefulWidget {
  static const suggestionHeight = 36.0;

  const _WorkspaceCard({
    super.key,
    required this.clip,
    required this.selecting,
    required this.picked,
    required this.suggestions,
    required this.reserveSuggestions,
    required this.autofocusSuggestion,
    required this.onConfirm,
    required this.onLoadCover,
    required this.onPressed,
  });

  final _WorkspaceClip clip;
  final bool selecting;
  final bool picked;
  final List<JsonMap> suggestions;
  final bool reserveSuggestions;
  final bool autofocusSuggestion;
  final ValueChanged<JsonMap>? onConfirm;
  final Future<String?> Function(String, int)? onLoadCover;
  final VoidCallback? onPressed;

  @override
  State<_WorkspaceCard> createState() => _WorkspaceCardState();
}

class _WorkspaceCardState extends State<_WorkspaceCard> {
  Future<String?>? _cover;
  final _focus = FocusNode(canRequestFocus: false);

  @override
  void initState() {
    super.initState();
    _loadVisibleCover();
  }

  @override
  void didUpdateWidget(covariant _WorkspaceCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clip.cover != widget.clip.cover ||
        oldWidget.clip.eventMs != widget.clip.eventMs ||
        oldWidget.clip.hasSource != widget.clip.hasSource) {
      _loadVisibleCover();
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _loadVisibleCover() {
    final clip = widget.clip;
    // Constructed by the viewport's sliver, so unopened groups and distant rows never request frames.
    _cover = clip.cover == null && clip.hasSource
        ? widget.onLoadCover?.call(clip.id, clip.eventMs)
        : null;
  }

  bool _showCard({bool scroll = false}) {
    final card = context.findRenderObject();
    if (card is! RenderBox || !card.hasSize) return false;
    final viewport = RenderAbstractViewport.of(card);
    final top = card.localToGlobal(Offset.zero, ancestor: viewport).dy;
    final overflow = top < -.5
        ? top
        : top + card.size.height - viewport.paintBounds.bottom;
    if (top >= -.5 && overflow <= .5) return true;
    if (scroll) {
      // Use the laid-out bounds: ensureVisible leaves the bottom clipped by
      // the pinned header's height inside a SliverMainAxisGroup.
      final position = Scrollable.of(context).position;
      position.jumpTo(
        (position.pixels + overflow).clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        ),
      );
    }
    return false;
  }

  void _revealAfterLayout() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _focus.hasFocus) _showCard(scroll: true);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) {
    final clip = widget.clip;
    final c = AppColors.of(context);
    final s = shooterStrings(context);
    final first = widget.suggestions.firstOrNull;
    final preview = Semantics(
      label: '${clip.sourceLabel(s)} · ${clip.time}',
      checked: widget.selecting ? widget.picked : null,
      child: TextButton(
        key: Key('shooter-workspace-clip-${clip.id}'),
        onPressed: widget.onPressed,
        style: shooterActionStyle(context, padding: EdgeInsets.zero).copyWith(
          foregroundColor: WidgetStatePropertyAll(c.textPrimary),
          backgroundColor: WidgetStatePropertyAll(
            widget.picked
                ? Color.alphaBlend(c.orange.withValues(alpha: .12), c.surface)
                : c.surface,
          ),
          side: WidgetStatePropertyAll(
            BorderSide(color: widget.picked ? c.orange : c.borderStrong),
          ),
          alignment: Alignment.centerLeft,
        ),
        child: ClipRRect(
          borderRadius: shooterActionRadius,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    FutureBuilder<String?>(
                      future: _cover,
                      builder: (_, shot) => _WorkspaceCover(
                        path: clip.cover ?? shot.data,
                        missingSource: !clip.hasSource,
                        isCrop: clip.crop != null,
                      ),
                    ),
                    if (widget.selecting)
                      Positioned(
                        top: 7,
                        right: 7,
                        child: Container(
                          width: 21,
                          height: 21,
                          decoration: BoxDecoration(
                            color: widget.picked ? c.orange : Colors.black54,
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(
                              color: widget.picked ? c.orange : Colors.white70,
                            ),
                          ),
                          child: widget.picked
                              ? Icon(Icons.check, size: 15, color: c.onOrange)
                              : null,
                        ),
                      )
                    else if (clip.hasSource)
                      const Center(
                        child: CircleAvatar(
                          radius: 15,
                          backgroundColor: Colors.black54,
                          child: Icon(
                            Icons.play_arrow,
                            size: 19,
                            color: Colors.white,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              SizedBox(
                height: 30,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      clip.time,
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (first == null) {
      return widget.reserveSuggestions
          ? Padding(
              padding: const EdgeInsets.only(
                bottom: _WorkspaceCard.suggestionHeight,
              ),
              child: preview,
            )
          : preview;
    }
    void confirm(JsonMap person) {
      // Focus can change before the scroll has painted the next card.
      if (_showCard()) widget.onConfirm?.call(person);
    }

    final card = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: CallbackShortcuts(
            bindings: {
              if (widget.onConfirm != null) ...{
                const SingleActivator(LogicalKeyboardKey.enter): () =>
                    confirm(first),
                const SingleActivator(LogicalKeyboardKey.numpadEnter): () =>
                    confirm(first),
              },
            },
            child: preview,
          ),
        ),
        SizedBox(
          height: _WorkspaceCard.suggestionHeight,
          child: Row(
            children: [
              for (final (index, person) in widget.suggestions.indexed)
                Flexible(
                  child: Padding(
                    padding: EdgeInsets.only(left: index == 0 ? 0 : 4),
                    child: Tooltip(
                      message: index == 0
                          ? s.shooterSuggestionEnter(
                              shooterName(context, person),
                            )
                          : shooterName(context, person),
                      child: TextButton(
                        key: Key('shooter-suggestion-${clip.id}-$index'),
                        autofocus: index == 0 && widget.autofocusSuggestion,
                        style:
                            shooterActionStyle(
                              context,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                            ).copyWith(
                              minimumSize: const WidgetStatePropertyAll(
                                Size(0, 30),
                              ),
                              foregroundColor: WidgetStatePropertyAll(
                                c.textPrimary,
                              ),
                              backgroundColor: WidgetStatePropertyAll(
                                c.surface,
                              ),
                              side: WidgetStatePropertyAll(
                                BorderSide(
                                  color: index == 0
                                      ? c.orange.withValues(alpha: .65)
                                      : c.borderStrong,
                                ),
                              ),
                            ),
                        onPressed: widget.onConfirm == null
                            ? null
                            : () => confirm(person),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                shooterName(context, person),
                                style: Theme.of(context).textTheme.labelMedium,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (index == 0) ...[
                              const SizedBox(width: 4),
                              Icon(
                                Icons.keyboard_return,
                                size: 12,
                                color: c.textSecondary,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
    return Focus(
      focusNode: _focus,
      includeSemantics: false,
      onFocusChange: (focused) {
        if (focused) _revealAfterLayout();
      },
      child: card,
    );
  }
}

class _WorkspaceCover extends StatelessWidget {
  const _WorkspaceCover({
    required this.path,
    required this.missingSource,
    this.isCrop = false,
  });

  final String? path;
  final bool missingSource;
  final bool isCrop;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final placeholder = ColoredBox(
      color: c.surface3,
      child: Center(
        child: Icon(
          missingSource ? Icons.videocam_off_outlined : Icons.image_outlined,
          color: c.textSecondary,
          size: 21,
        ),
      ),
    );
    if (path == null || path!.isEmpty) return placeholder;
    return ColoredBox(
      color: c.surface3,
      child: Image.file(
        File(path!),
        fit: isCrop ? BoxFit.contain : BoxFit.cover,
        cacheWidth: 640,
        errorBuilder: (_, _, _) => placeholder,
      ),
    );
  }
}
