part of 'shooter_controls.dart';

class _ShooterWorkspace extends ConsumerStatefulWidget {
  const _ShooterWorkspace({
    required this.model,
    required this.openPending,
    required this.onPause,
    required this.onLoadCover,
    required this.onRerun,
    this.onRerunFull,
  });

  final ShooterGrouping model;
  final bool openPending;
  final Future<void> Function() onPause;
  final Future<String?> Function(String, int)? onLoadCover;
  final VoidCallback? onRerun;
  final VoidCallback? onRerunFull;

  @override
  ConsumerState<_ShooterWorkspace> createState() => _ShooterWorkspaceState();
}

class _ShooterWorkspaceState extends ConsumerState<_ShooterWorkspace> {
  late JsonMap _current =
      (widget.openPending ? null : widget.model.groups.firstOrNull) ??
      {'id': null};
  String? get _currentId => _current['id'] as String?;
  final _picks = <String>{};
  final _referencePicks = <String>{};
  bool _rememberToRoster = false;
  String? _existingRosterMemberId;
  String? _anchor;
  String? _cursor;
  final _selectionFocus = FocusNode();
  final _gridScroll = ScrollController();
  final _cardKeys = <String, GlobalKey<_WorkspaceCardState>>{};
  final _headerKeys = <(String?, Object?), GlobalKey>{};
  int _navigation = 0;
  static const _guideSeen = 'shooter_workspace_guide_seen_v1';
  @override
  void initState() {
    super.initState();
    unawaited(_loadPersonOrder());
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted || prefs.getBool(_guideSeen) == true) return;
      if (ModalRoute.isCurrentOf(context) != true) return;
      final shown = _help();
      await prefs.setBool(_guideSeen, true);
      await shown;
    });
  }

  Future<void> _loadPersonOrder() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList(shooterOrderPreferenceKey(widget.model));
    if (!mounted || saved == null) return;
    final available = {
      for (final person in [...widget.model.groups, ...widget.model.members])
        person['id'] as String,
    };
    setState(() {
      _personOrder
        ..clear()
        ..addAll(saved.where(available.contains))
        ..addAll(available.where((id) => !saved.contains(id)));
    });
  }

  Future<void> _savePersonOrder() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      shooterOrderPreferenceKey(widget.model),
      _personOrder,
    );
    ref.invalidate(shooterBindingsProvider);
  }

  // Order groups: 0 = roster regulars, 1 = other named players of this game,
  // 2 = unnamed groups (they hold no key with a roster and are never moved).
  // Keys follow the order inside a class, so people never cross classes.
  int _orderClass(String id) {
    final model = widget.model;
    final anonymous = id == _currentId
        ? _current['anonymous'] == true
        : model.groups.any((g) => g['id'] == id && g['anonymous'] == true);
    if (model.roster == null) return anonymous ? 1 : 0;
    if (model.members.any((m) => m['id'] == id)) return 0;
    return anonymous ? 2 : 1;
  }

  List<String> _visiblePeers(String id) {
    final kind = _orderClass(id);
    return [
      for (final other in _personOrder)
        if (_visibleIds.contains(other) && _orderClass(other) == kind) other,
    ];
  }

  (bool up, bool down) _nudgeState(String id) {
    if (widget.model.roster != null && _orderClass(id) == 2) {
      return (false, false);
    }
    final peers = _visiblePeers(id);
    final index = peers.indexOf(id);
    return (index > 0, index >= 0 && index < peers.length - 1);
  }

  void _reorderPerson(String draggedId, String targetId) {
    if (draggedId == targetId) return;
    final kind = _orderClass(draggedId);
    if (kind != _orderClass(targetId) ||
        (widget.model.roster != null && kind == 2)) {
      return;
    }
    setState(() {
      final from = _personOrder.indexOf(draggedId);
      final to = _personOrder.indexOf(targetId);
      if (from < 0 || to < 0) return;
      _personOrder.removeAt(from);
      _personOrder.insert(to, draggedId);
    });
    unawaited(_savePersonOrder());
  }

  void _nudgePerson(String id, int delta) {
    final peers = _visiblePeers(id);
    final index = peers.indexOf(id);
    final to = index + delta;
    if (index < 0 || to < 0 || to >= peers.length) return;
    _reorderPerson(id, peers[to]);
  }

  Future<void> _help() {
    final s = shooterStrings(context);
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('shooter-workspace-guide'),
        title: Text(s.shooterHelp),
        scrollable: true,
        content: SizedBox(
          width: 390,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (icon, text) in [
                (Icons.slow_motion_video, s.shooterHelpPreview),
                (Icons.drive_file_move_outline, s.shooterHelpMove),
                (Icons.keyboard_outlined, s.shooterHelpBatch),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(icon, size: 20),
                      const SizedBox(width: 12),
                      Expanded(child: Text(text)),
                    ],
                  ),
                ),
            ],
          ),
        ),
        actions: [
          FilledButton(
            key: const Key('shooter-guide-done'),
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.shooterGotIt),
          ),
        ],
      ),
    );
  }

  Future<void> _back(int count) async {
    if (count > 0) {
      final s = shooterStrings(context);
      final discard = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(s.shooterLeaveSelection),
          content: Text(s.shooterWorkspaceSelected(count)),
          actions: [
            TextButton(
              autofocus: true,
              key: const Key('shooter-stay'),
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(s.shooterKeepEditing),
            ),
            FilledButton(
              key: const Key('shooter-leave'),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(s.shooterBack),
            ),
          ],
        ),
      );
      if (discard != true || !mounted) return;
    }
    context.pop();
  }

  Future<void> _focusCard(String id, int direction) async {
    final generation = ++_navigation;
    final group = _currentId;
    while (mounted &&
        generation == _navigation &&
        group == _currentId &&
        _gridScroll.hasClients) {
      final card = _cardKeys[id]?.currentState;
      if (card != null) {
        card._focus.requestFocus();
        card._showCard(scroll: true);
        return;
      }
      // Slivers only build visible cards. Advance until the target row is laid out.
      final position = _gridScroll.position;
      final offset =
          (position.pixels + direction * position.viewportDimension * .75)
              .clamp(position.minScrollExtent, position.maxScrollExtent);
      if (offset == position.pixels) return;
      position.jumpTo(offset);
      await WidgetsBinding.instance.endOfFrame;
    }
  }

  late final _personOrder = <String>[
    ...{
      for (final person in [...widget.model.groups, ...widget.model.members])
        person['id'] as String,
    },
  ];
  final _groupScroll = ScrollController();
  final _targetListFocus = FocusNode(canRequestFocus: false);
  final _moveFocus = FocusNode();
  final _clipOffsets = PageStorageBucket();
  final _coverRequests = <(String, String, int), Future<String?>>{};
  final _covers = <(String, String, int), String>{};
  bool _selecting = false;
  bool _choosing = false;
  bool _dragging = false;
  bool _foldSmallGroups = false;
  bool _expandZeroRegulars = false;
  bool _renaming = false;
  bool _showingOriginal = false;
  JsonMap? _target;
  String? _notice;
  bool _canUndoMove = false;
  bool _lastActionWasNonShot = false;
  Set<String> _visibleIds = {};
  String? _dismissedLikeSignature;
  bool _likeOpen = false;

  @override
  void dispose() {
    _gridScroll.dispose();
    _selectionFocus.dispose();
    _groupScroll.dispose();
    _targetListFocus.dispose();
    _moveFocus.dispose();
    super.dispose();
  }

  (String, String, int)? _coverKey(_WorkspaceClip clip) {
    final vid = clip.video?['id'] as String?;
    final source = clip.sourcePath;
    if (!clip.hasSource || vid == null || source == null) return null;
    if (clip.crop != null && clip.shooterRect == null) return null;
    return (vid, source, clip.releaseMs);
  }

  String? _cachedCover(_WorkspaceClip clip) {
    final key = _coverKey(clip);
    return key == null ? null : _covers[key];
  }

  Future<String?>? _loadCover(_WorkspaceClip clip) {
    final loader = widget.onLoadCover;
    final key = _coverKey(clip);
    if (loader == null || key == null) return null;
    if (_covers.containsKey(key)) return null;
    return _coverRequests.putIfAbsent(key, () {
      final future = loader(key.$1, key.$3);
      future.then(
        (path) {
          if (path != null && path.isNotEmpty) {
            _covers[key] = path;
          } else {
            _coverRequests.remove(key);
          }
        },
        onError: (_, _) {
          _coverRequests.remove(key);
        },
      );
      return future;
    });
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
        // A removed group's clips can enter the new sliver in the same frame.
        // Its focus keys belong to the previous grid's render tree.
        _cardKeys.clear();
        _cursor = null;
        _anchor = null;
        _renaming = false;
        _selecting = false;
        _picks.clear();
      });
    }
  }

  Future<void> _createGroup({Iterable<String>? clips}) async {
    final model = widget.model;
    if (!model.editable || _choosing) return;
    final s = shooterStrings(context);
    final names = {
      for (final g in [...model.groups, ...model.members]) _groupName(g),
    };
    var number = model.groups.length + 1;
    while (names.contains(s.shooterDefaultGroupName(number))) {
      number++;
    }
    final proposed = s.shooterDefaultGroupName(number);
    final ids = clips?.toList() ?? <String>[];
    final inGame = {for (final g in model.groups) g['id']};
    final regulars = [
      for (final m in model.members)
        if (!inGame.contains(m['id'])) m,
    ];
    final picked = clips == null
        ? await _nameOrRosterMember(
            context,
            s.shooterCreateGroup,
            proposed,
            regulars,
          )
        : (name: proposed, member: null);
    if (picked == null ||
        !mounted ||
        !identical(ref.read(shooterGroupingProvider), model) ||
        !model.editable) {
      return;
    }
    // A typed name that matches a roster regular means that regular, not a duplicate.
    final regular =
        picked.member ??
        regulars.where((m) => m['name'] == picked.name).firstOrNull;
    if (regular != null) {
      if (ids.isNotEmpty) await _move(model, regular, ids);
      if (!mounted || model.error != null) return;
      _chooseGroup(regular);
      return;
    }
    final name = picked.name!;
    await model.edit({
      'op': 'create_group',
      'name': name,
      'candidate_ids': ids,
    });
    if (!mounted ||
        model.error != null ||
        !identical(ref.read(shooterGroupingProvider), model)) {
      return;
    }
    final group = model.groups.firstWhere(
      (g) => g['id'] == model.data['created_group_id'],
    );
    _chooseGroup(group);
    setState(() {
      _renaming = true;
      _notice = ids.isEmpty ? null : s.shooterWorkspaceMoved(ids.length, name);
      _canUndoMove = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _groupScroll.hasClients && _currentId == group['id']) {
        _groupScroll.jumpTo(_groupScroll.position.maxScrollExtent);
      }
    });
  }

  Future<void> _rename(
    ShooterGrouping model,
    String name,
    List<_WorkspaceClip> clips,
  ) async {
    if (!model.editable) return;
    final id = _currentId;
    if (id == null) return;
    if (_rememberToRoster) {
      final rosterMembers = model.members;
      final duplicate =
          _existingRosterMemberId == null &&
          rosterMembers.any(
            (member) => member['name'] == name && member['id'] != id,
          );
      if (duplicate || _referencePicks.isEmpty || _referencePicks.length > 2) {
        setState(
          () => _notice = duplicate
              ? shooterStrings(context).shooterRosterNameConflict
              : shooterStrings(context).shooterReferencePickHint,
        );
        return;
      }
      await model.edit({
        'op': 'remember_group',
        'shooter_id': id,
        'name': name,
        if (_existingRosterMemberId != null)
          'existing_member_id': _existingRosterMemberId,
        'reference_candidate_ids': _referencePicks.toList(),
      });
    } else if (name != _groupName(_current)) {
      await model.edit({'op': 'rename', 'shooter_id': id, 'name': name});
    }
    if (!mounted || model.error != null || _currentId != id) return;
    setState(() {
      _current = {..._current, 'name': name, 'anonymous': false};
      _renaming = false;
      _notice = null;
      _canUndoMove = false;
      _rememberToRoster = false;
      _referencePicks.clear();
      _existingRosterMemberId = null;
    });
  }

  void _cancelRename() => setState(() {
    _renaming = false;
    _rememberToRoster = false;
    _referencePicks.clear();
    _existingRosterMemberId = null;
  });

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

  void _pick(String id, List<String> ordered) {
    final from = _anchor == null ? -1 : ordered.indexOf(_anchor!);
    final to = ordered.indexOf(id);
    setState(() {
      if (HardwareKeyboard.instance.isShiftPressed && from >= 0 && to >= 0) {
        _picks.addAll(
          from <= to
              ? ordered.getRange(from, to + 1)
              : ordered.getRange(to, from + 1),
        );
      } else {
        _anchor = id;
        final keyboard = HardwareKeyboard.instance;
        if (_picks.contains(id) &&
            !keyboard.isMetaPressed &&
            !keyboard.isControlPressed) {
          _picks.remove(id);
        } else {
          _picks.add(id);
        }
      }
      _selecting = true;
      if (_picks.isEmpty) {
        _choosing = false;
        _target = null;
      }
    });
    _cardKeys[id]?.currentState?._focus.requestFocus();
  }

  KeyEventResult _previewShortcut(FocusNode _, KeyEvent event) {
    final watch = const SingleActivator(
      LogicalKeyboardKey.keyV,
      includeRepeats: false,
    ).accepts(event, HardwareKeyboard.instance);
    if (!watch || _renaming || _choosing || _showingOriginal) {
      return KeyEventResult.ignored;
    }
    final cards = _cardKeys.values.map((key) => key.currentState).nonNulls;
    final card =
        cards
            .where((card) => card._hover.currentState?._zoomed == true)
            .firstOrNull ??
        cards.where((card) => card._focus.hasFocus).firstOrNull;
    if (card == null) return KeyEventResult.ignored;
    card.widget.onOpen();
    return KeyEventResult.handled;
  }

  void _selectAll(Set<String> ids) {
    setState(() {
      _selecting = true;
      _picks.addAll(ids);
    });
  }

  void _clearSelection() {
    setState(() {
      _picks.clear();
      _anchor = null;
      _choosing = false;
      _target = null;
    });
  }

  Future<void> _move(
    ShooterGrouping model,
    JsonMap target,
    Iterable<String> ids, {
    List<String>? pendingOrder,
  }) async {
    if (!model.editable || target['id'] == _currentId || ids.isEmpty) return;
    final moved = ids.toSet();
    final sourceGroup = _currentId;
    final cursor = _cursor;
    final name = _groupName(target);
    await model.edit({
      'op': 'assign',
      'candidate_ids': moved.toList(),
      if (target['id'] == _newPerson)
        'name': target['name']
      else
        'shooter_id': target['id'],
    });
    if (!mounted || model.error != null) return;
    setState(() {
      _picks.clear();
      _anchor = null;
      _selecting = false;
      _choosing = false;
      _target = null;
      _notice = shooterStrings(
        context,
      ).shooterWorkspaceMoved(moved.length, name);
      _canUndoMove = true;
      _lastActionWasNonShot = false;
    });
    if (pendingOrder == null || _currentId != sourceGroup) return;
    final index = cursor == null ? -1 : pendingOrder.indexOf(cursor);
    final next = [
      ...pendingOrder.skip(index + 1),
      ...pendingOrder.take(index + 1),
    ].where((id) => !moved.contains(id)).firstOrNull;
    if (next == null) {
      _selectionFocus.requestFocus();
      return;
    }
    _chooseGroup({'id': null});
    // A previously scrolled pending group can reopen below its first clip.
    final direction = sourceGroup == null && pendingOrder.indexOf(next) > index
        ? 1
        : -1;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _focusCard(next, direction),
    );
  }

  Future<void> _markNonShot(
    ShooterGrouping model,
    Iterable<String> targetIds,
    Set<String> currentIds,
  ) async {
    final ids = targetIds.where(currentIds.contains).toSet().toList();
    if (ids.isEmpty || !model.editable) return;
    final ok = await ref
        .read(projectProvider.notifier)
        .setCandidatesNonShot(ids, nonShot: true, showNotice: false);
    if (!mounted || !ok) return;
    setState(() {
      _picks.removeAll(ids);
      if (ids.contains(_anchor)) _anchor = null;
      if (ids.contains(_cursor)) _cursor = null;
      if (_picks.isEmpty) _selecting = false;
      _choosing = false;
      _target = null;
      _notice = shooterStrings(
        context,
      ).shooterWorkspaceMarkedNonShot(ids.length);
      _canUndoMove = true;
      _lastActionWasNonShot = true;
    });
  }

  Future<void> _applyLikeness(
    ShooterGrouping model,
    JsonMap person,
    List<String> ids,
  ) async {
    if (!model.manualEditable || ids.isEmpty) return;
    final name = shooterName(context, person);
    await model.edit({
      'op': 'assign',
      'candidate_ids': ids,
      'shooter_id': person['id'],
    }, allowWhileRunning: true);
    if (!mounted || model.error != null) return;
    setState(() {
      _picks.removeAll(ids);
      if (_picks.isEmpty) {
        _selecting = false;
        _anchor = null;
      }
      _choosing = false;
      _target = null;
      _notice = shooterStrings(context).shooterWorkspaceMoved(ids.length, name);
      _canUndoMove = true;
      _lastActionWasNonShot = false;
    });
  }

  Future<void> _syncRoster(ShooterGrouping model) async {
    final roster = model.roster?['name']?.toString();
    if (!model.editable || roster == null) return;
    await model.edit({'op': 'sync_roster_members'});
    if (!mounted || model.error != null) return;
    final added = (model.data['synced_member_ids'] as List?)?.length ?? 0;
    setState(() {
      _notice = shooterStrings(context).shooterRosterSynced(added, roster);
      _canUndoMove = false;
    });
  }

  Future<void> _undo(ShooterGrouping model) async {
    if (_lastActionWasNonShot) {
      await ref.read(projectProvider.notifier).undoReview();
      if (!mounted) return;
      setState(() {
        _notice = shooterStrings(context).shooterWorkspaceUndone;
        _canUndoMove = false;
        _lastActionWasNonShot = false;
      });
      return;
    }
    if (!model.editable || model.data['can_undo'] != true) return;
    await model.edit({'op': 'undo'});
    if (!mounted || model.error != null) return;
    if (_current['local_group'] == true &&
        !model.groups.any((g) => g['id'] == _currentId)) {
      _chooseGroup({'id': null});
    }
    setState(() {
      _notice = shooterStrings(context).shooterWorkspaceUndone;
      _canUndoMove = false;
      _lastActionWasNonShot = false;
    });
  }

  Future<void> _confirmSuggestion(
    _WorkspaceClip clip,
    ShooterGrouping model,
    JsonMap person,
    String? next,
    int direction,
  ) async {
    if (!model.editable) return;
    await model.assignClip(clip.id, person['id'] as String);
    if (!mounted || model.error != null) return;
    setState(() {
      _picks.remove(clip.id);
      _notice = shooterStrings(
        context,
      ).shooterWorkspaceMoved(1, shooterName(context, person));
      _canUndoMove = true;
      _lastActionWasNonShot = false;
    });
    if (next != null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _focusCard(next, direction),
      );
    }
  }

  static const _newPerson = '__new_person__';

  Future<void> _chooseNewPerson() async {
    final name = await _name(context, shooterStrings(context).shooterNew);
    if (mounted && name != null && _choosing) {
      setState(() => _target = {'id': _newPerson, 'name': name});
    }
  }

  Future<void> _preview(_WorkspaceClip clip, ShooterGrouping model) async {
    if (_showingOriginal) return;
    _showingOriginal = true;
    final _PreviewAction? result;
    try {
      await widget.onPause();
      if (!mounted) return;
      final canSaveReference =
          clip.crop != null &&
          !clip.referenceRejected &&
          clip.assignment?['source'] == 'manual' &&
          model.members.any((p) => p['id'] == clip.assignment?['shooter_id']);
      result = await showDialog<_PreviewAction>(
        context: context,
        builder: (_) => _ShooterClipPreview(
          clip: clip,
          canSaveReference: canSaveReference && model.editable,
          canMarkReference: model.editable,
          canConfirm:
              clip.assignment?['can_confirm_reference'] == true &&
              model.editable,
        ),
      );
    } finally {
      _showingOriginal = false;
    }
    if (!mounted) return;
    _cardKeys[clip.id]?.currentState?._focus.requestFocus();
    switch (result) {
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
    ref.watch(shooterBindingsProvider);
    final s = shooterStrings(context);
    if (!identical(model, widget.model)) {
      return PopScope(
        canPop: false,
        child: Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            title: TextButton.icon(
              onPressed: () => _back(0),
              icon: const Icon(Icons.arrow_back),
              label: Text(s.shooterBack),
            ),
          ),
        ),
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
    final activeGroups = groups.keys.toSet();
    // Zero-clip regulars stay visible (muted) when <= 5, and collapse behind
    // one toggle row when > 5 (auto-expanding while choosing or dragging).
    final hiddenMembers = [
      for (final member in model.members)
        if (!activeGroups.contains(member['id'])) member,
    ];
    for (final member in hiddenMembers) {
      groups.putIfAbsent(member['id'] as String, () => member);
    }
    for (final id in groups.keys.nonNulls) {
      if (!_personOrder.contains(id)) _personOrder.add(id);
    }
    final orderedPeople = _personOrder.where(activeGroups.contains).toList();
    final people = [for (final id in orderedPeople) groups[id]!];
    final zeroRegularsAlwaysVisible = hiddenMembers.length <= 5;
    final showZeroRegulars =
        hiddenMembers.isNotEmpty &&
        (zeroRegularsAlwaysVisible ||
            _expandZeroRegulars ||
            _choosing ||
            _dragging);
    _visibleIds = {
      ...activeGroups.whereType<String>(),
      if (showZeroRegulars)
        for (final m in hiddenMembers) m['id'] as String,
    };
    // Regulars first, then this game's other named players: the same order in
    // which the keys are dealt out.
    final regularIds = {for (final m in model.members) m['id']};
    final namedAll = people
        .where((group) => group['anonymous'] != true)
        .toList();
    final namedPeople = model.roster == null
        ? namedAll
        : [
            ...namedAll.where((g) => regularIds.contains(g['id'])),
            ...namedAll.where((g) => !regularIds.contains(g['id'])),
          ];
    final bindingSlots = ref.watch(shooterBindingsProvider).asData?.value;
    final keptKeys = [
      for (final member in hiddenMembers)
        if (bindingSlots?[member['id']] case final slot?)
          (slot: slot, name: shooterName(context, member)),
    ]..sort((a, b) => a.slot.compareTo(b.slot));
    final unnamedPeople =
        people.where((group) => group['anonymous'] == true).toList()..sort(
          (a, b) => ((b['candidate_ids'] as List?)?.length ?? 0).compareTo(
            (a['candidate_ids'] as List?)?.length ?? 0,
          ),
        );
    final visibleUnnamed = _foldSmallGroups
        ? unnamedPeople
              .where(
                (group) => ((group['candidate_ids'] as List?)?.length ?? 0) > 2,
              )
              .toList()
        : unnamedPeople;
    final shortcutPeople = [...people, ...hiddenMembers];
    final quickAll = [
      for (final id in _personOrder)
        if (id != _currentId &&
            groups[id] != null &&
            groups[id]!['anonymous'] != true &&
            (activeGroups.contains(id) ||
                hiddenMembers.any((m) => m['id'] == id)))
          groups[id]!,
    ];
    final quickPeople = model.roster == null
        ? quickAll
        : [
            ...quickAll.where((g) => regularIds.contains(g['id'])),
            ...quickAll.where((g) => !regularIds.contains(g['id'])),
          ];
    final current = groups[_currentId]!;
    final clips = grouped[_currentId] ?? [];
    final sections = _clipSections(clips, pending: _currentId == null);
    final currentIds = {for (final clip in clips) clip.id};
    final count = _picks.where(currentIds.contains).length;
    final c = AppColors.of(context);
    final style = shooterActionStyle(
      context,
      padding: const EdgeInsets.symmetric(horizontal: 10),
    );
    final enabled = model.editable;
    final likenesses = shooterLikenesses(
      model,
      candidates: project.candidates,
      label: (candidate) {
        final time = _clipTime(candidate) ?? '';
        final number =
            videoOrder[candidate['video_id'] ?? project.video?['id']];
        return videos.length > 1 && number != null
            ? '${s.shooterWorkspaceVideo(number)} · $time'
            : time;
      },
    );
    final likeSignature = shooterLikenessSignature(likenesses);
    final showLikeness =
        likenesses.isNotEmpty && likeSignature != _dismissedLikeSignature;
    final allClips = {
      for (final list in grouped.values)
        for (final clip in list) clip.id: clip,
    };
    void assignTo(JsonMap person) {
      final ids = count > 0
          ? _picks.where(currentIds.contains)
          : [if (currentIds.contains(_cursor)) _cursor!];
      final pending = _currentId == null
          ? sections
          : _clipSections(grouped[null] ?? [], pending: true);
      _move(
        model,
        person,
        ids,
        pendingOrder: [
          for (final section in pending.values)
            for (final clip in section) clip.id,
        ],
      );
    }

    final page = Scaffold(
      key: const Key('shooter-workspace-page'),
      backgroundColor: c.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, bounds) {
            final sidebarWidth = (bounds.maxWidth * .21).clamp(108.0, 242.0);
            final compact = sidebarWidth - 76 < 210;
            final showNudge = sidebarWidth >= 220;
            return Column(
              children: [
                _WorkspaceHeader(
                  model: model,
                  project: project,
                  onMenu: (action) => _menu(action, model, current, clips),
                  onBack: () => _back(count),
                  onHelp: _help,
                  choosing: _choosing,
                  currentId: _currentId,
                  canRerun: widget.onRerun != null,
                  onRoster: () => _rosterPicker(context, ref, model),
                  onSync: () => _syncRoster(model),
                ),
                if (showLikeness) ...[
                  ShooterLikenessBar(
                    likenesses: likenesses,
                    expanded: _likeOpen,
                    onToggle: () => setState(() => _likeOpen = !_likeOpen),
                    onDismiss: () => setState(() {
                      _dismissedLikeSignature = likeSignature;
                      _likeOpen = false;
                    }),
                  ),
                  if (_likeOpen)
                    ConstrainedBox(
                      key: const Key('shooter-like-panel'),
                      constraints: BoxConstraints(
                        maxHeight: (bounds.maxHeight * .38).clamp(180.0, 320.0),
                      ),
                      child: ColoredBox(
                        color: c.surface,
                        child: SingleChildScrollView(
                          child: ShooterLikenessPanel(
                            likenesses: likenesses,
                            editable: model.manualEditable,
                            onAssign: (person, ids) =>
                                _applyLikeness(model, person, ids),
                            onPreview: (id) {
                              final clip = allClips[id];
                              if (clip != null) _preview(clip, model);
                            },
                          ),
                        ),
                      ),
                    ),
                ],
                Container(
                  width: double.infinity,
                  color: c.surface2,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  child: Builder(
                    builder: (context) {
                      final isMac =
                          Theme.of(context).platform == TargetPlatform.macOS;
                      final nonShotKey = isMac ? '⌫ / ⇧X' : 'Del / ⇧X';
                      final undoKey = isMac ? '⌘Z' : 'Ctrl+Z';
                      return Text(
                        count > 0
                            ? s.shooterWorkspaceHintSelected(count, nonShotKey)
                            : bounds.maxWidth < 680
                            ? s.shooterWorkspaceHintShort(nonShotKey)
                            : s.shooterWorkspaceHint(undoKey, nonShotKey),
                        key: const Key('shooter-workspace-hint'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      );
                    },
                  ),
                ),
                if (model.running) const LinearProgressIndicator(),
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
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  16,
                                  12,
                                  10,
                                ),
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
                                    child: CustomScrollView(
                                      key: const Key(
                                        'shooter-workspace-groups',
                                      ),
                                      controller: _groupScroll,
                                      slivers: [
                                        SliverPadding(
                                          padding: EdgeInsets.fromLTRB(
                                            compact ? 8 : 12,
                                            4,
                                            compact ? 8 : 12,
                                            0,
                                          ),
                                          sliver: SliverList.list(
                                            children: [
                                              _groupRow(
                                                groups[null]!,
                                                grouped[null] ?? [],
                                                enabled,
                                                compact,
                                                currentIds,
                                                showNudge: showNudge,
                                              ),
                                              if (namedPeople.isNotEmpty ||
                                                  hiddenMembers.isNotEmpty)
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.fromLTRB(
                                                        8,
                                                        8,
                                                        4,
                                                        4,
                                                      ),
                                                  child: Text(
                                                    s.shooterGroupNamedSection,
                                                    style: Theme.of(
                                                      context,
                                                    ).textTheme.labelSmall,
                                                  ),
                                                ),
                                              if (hiddenMembers.length > 5 &&
                                                  !showZeroRegulars &&
                                                  keptKeys.isNotEmpty)
                                                _keptKeysHint(keptKeys),
                                              for (final group in namedPeople.where(
                                                (g) =>
                                                    regularIds.contains(g['id']),
                                              ))
                                                _groupRow(
                                                  group,
                                                  grouped[group['id']] ?? [],
                                                  enabled,
                                                  compact,
                                                  currentIds,
                                                  showNudge: showNudge,
                                                ),
                                              if (zeroRegularsAlwaysVisible &&
                                                  hiddenMembers.isNotEmpty)
                                                for (final member
                                                    in hiddenMembers)
                                                  _groupRow(
                                                    member,
                                                    const [],
                                                    enabled,
                                                    compact,
                                                    currentIds,
                                                    showNudge: showNudge,
                                                    muted: true,
                                                  ),
                                              for (final group in namedPeople.where(
                                                (g) =>
                                                    !regularIds.contains(g['id']),
                                              ))
                                                _groupRow(
                                                  group,
                                                  grouped[group['id']] ?? [],
                                                  enabled,
                                                  compact,
                                                  currentIds,
                                                  showNudge: showNudge,
                                                ),
                                              if (unnamedPeople.isNotEmpty) ...[
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.fromLTRB(
                                                        8,
                                                        12,
                                                        4,
                                                        2,
                                                      ),
                                                  child: Text(
                                                    s.shooterGroupUnnamedSection,
                                                    style: Theme.of(
                                                      context,
                                                    ).textTheme.labelSmall,
                                                  ),
                                                ),
                                                Material(
                                                  type:
                                                      MaterialType.transparency,
                                                  child: CheckboxListTile(
                                                    key: const Key(
                                                      'shooter-fold-small-groups',
                                                    ),
                                                    dense: true,
                                                    contentPadding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 8,
                                                        ),
                                                    title: Text(
                                                      s.shooterFoldSmallGroups,
                                                      style: Theme.of(
                                                        context,
                                                      ).textTheme.labelSmall,
                                                    ),
                                                    value: _foldSmallGroups,
                                                    onChanged: (value) =>
                                                        setState(
                                                          () =>
                                                              _foldSmallGroups =
                                                                  value == true,
                                                        ),
                                                  ),
                                                ),
                                                for (final group
                                                    in visibleUnnamed)
                                                  _groupRow(
                                                    group,
                                                    grouped[group['id']] ?? [],
                                                    enabled,
                                                    compact,
                                                    currentIds,
                                                    showNudge: showNudge,
                                                  ),
                                              ],
                                              if (hiddenMembers.length > 5) ...[
                                                Material(
                                                  type:
                                                      MaterialType.transparency,
                                                  child: InkWell(
                                                    key: const Key(
                                                      'shooter-zero-regulars-toggle',
                                                    ),
                                                    borderRadius:
                                                        shooterActionRadius,
                                                    onTap: () => setState(
                                                      () =>
                                                          _expandZeroRegulars =
                                                              !_expandZeroRegulars,
                                                    ),
                                                    child: Padding(
                                                      padding:
                                                          const EdgeInsets.fromLTRB(
                                                            8,
                                                            8,
                                                            6,
                                                            6,
                                                          ),
                                                      child: Row(
                                                        children: [
                                                          Expanded(
                                                            child: Text(
                                                              s.shooterZeroRegularsToggle(
                                                                hiddenMembers
                                                                    .length,
                                                              ),
                                                              maxLines: 1,
                                                              overflow:
                                                                  TextOverflow
                                                                      .ellipsis,
                                                              style: Theme.of(context)
                                                                  .textTheme
                                                                  .labelSmall
                                                                  ?.copyWith(
                                                                    color: c
                                                                        .textTertiary,
                                                                  ),
                                                            ),
                                                          ),
                                                          Icon(
                                                            showZeroRegulars
                                                                ? Icons
                                                                      .keyboard_arrow_up
                                                                : Icons
                                                                      .keyboard_arrow_down,
                                                            size: 16,
                                                            color:
                                                                c.textTertiary,
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                if (showZeroRegulars)
                                                  for (final member
                                                      in hiddenMembers)
                                                    _groupRow(
                                                      member,
                                                      const [],
                                                      enabled,
                                                      compact,
                                                      currentIds,
                                                      showNudge: showNudge,
                                                      muted: true,
                                                    ),
                                              ],
                                              if (_choosing)
                                                TextButton.icon(
                                                  onPressed: enabled
                                                      ? _chooseNewPerson
                                                      : null,
                                                  icon: const Icon(
                                                    Icons
                                                        .person_add_alt_outlined,
                                                    size: 16,
                                                  ),
                                                  label: Text(
                                                    s.shooterNew,
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                  style: style,
                                                ),
                                            ],
                                          ),
                                        ),
                                        if (!_choosing)
                                          SliverFillRemaining(
                                            hasScrollBody: false,
                                            child: _newGroupTarget(currentIds),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              if (!_choosing)
                                _newGroupTarget(currentIds, button: true),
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
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minHeight: 48,
                                ),
                                child: _groupHeader(
                                  model,
                                  current,
                                  clips.length,
                                  style,
                                  compact,
                                  clips,
                                ),
                              ),
                            ),
                            Divider(height: 1, color: c.border),
                            Expanded(
                              child: PageStorage(
                                bucket: _clipOffsets,
                                child: _clipGrid(model, sections),
                              ),
                            ),
                            if (_selecting || _notice != null)
                              _footer(
                                model,
                                count,
                                currentIds,
                                style,
                                quickPeople,
                                assignTo,
                              ),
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
      ),
    );
    return PopScope(
      canPop: false,
      child: CallbackShortcuts(
        bindings: {
          if (enabled && !_renaming && !_choosing)
            for (final person in shortcutPeople)
              if (ref.read(shooterBindingsProvider).asData?.value[person['id']
                      as String]
                  case final slot?)
                if (shooterShortcutKey(slot) case final key?)
                  SingleActivator(key, includeRepeats: false): () =>
                      assignTo(person),
          if (enabled && !_renaming && !_choosing) ...{
            const SingleActivator(
              LogicalKeyboardKey.backspace,
              includeRepeats: false,
            ): () => _markNonShot(
              model,
              count > 0
                  ? _picks.where(currentIds.contains)
                  : [if (currentIds.contains(_cursor)) _cursor!],
              currentIds,
            ),
            const SingleActivator(
              LogicalKeyboardKey.delete,
              includeRepeats: false,
            ): () => _markNonShot(
              model,
              count > 0
                  ? _picks.where(currentIds.contains)
                  : [if (currentIds.contains(_cursor)) _cursor!],
              currentIds,
            ),
            const SingleActivator(
              LogicalKeyboardKey.keyX,
              shift: true,
              includeRepeats: false,
            ): () => _markNonShot(
              model,
              count > 0
                  ? _picks.where(currentIds.contains)
                  : [if (currentIds.contains(_cursor)) _cursor!],
              currentIds,
            ),
          },
          if (enabled && !_renaming && !_choosing)
            for (final meta in [false, true]) ...{
              SingleActivator(
                LogicalKeyboardKey.keyA,
                control: !meta,
                meta: meta,
                includeRepeats: false,
              ): () =>
                  _selectAll(currentIds),
              if (_canUndoMove &&
                  (_lastActionWasNonShot || model.data['can_undo'] == true))
                SingleActivator(
                  LogicalKeyboardKey.keyZ,
                  control: !meta,
                  meta: meta,
                  includeRepeats: false,
                ): () =>
                    _undo(model),
            },
          if (count > 0 && enabled && !_renaming)
            const SingleActivator(
              LogicalKeyboardKey.escape,
              includeRepeats: false,
            ): _clearSelection,
          if (_renaming && !model.busy)
            const SingleActivator(LogicalKeyboardKey.escape): _cancelRename,
        },
        child: Focus(
          focusNode: _selectionFocus,
          onKeyEvent: _previewShortcut,
          skipTraversal: true,
          child: page,
        ),
      ),
    );
  }

  Widget _newGroupTarget(Set<String> currentIds, {bool button = false}) {
    final c = AppColors.of(context);
    final s = shooterStrings(context);
    return DragTarget<Set<String>>(
      key: Key(button ? 'shooter-new-group-footer' : 'shooter-new-group-drop'),
      onWillAcceptWithDetails: (details) =>
          widget.model.editable &&
          !_renaming &&
          details.data.any(currentIds.contains),
      onAcceptWithDetails: (details) =>
          _createGroup(clips: details.data.where(currentIds.contains)),
      builder: (_, accepted, _) {
        final hovering = accepted.isNotEmpty;
        return ColoredBox(
          color: hovering
              ? Color.alphaBlend(c.orange.withValues(alpha: .12), c.surface)
              : c.surface,
          child: button
              ? Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  child: OutlinedButton.icon(
                    key: const Key('shooter-create-group'),
                    style: shooterActionStyle(
                      context,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                    onPressed: widget.model.editable ? _createGroup : null,
                    icon: const Icon(Icons.add, size: 16),
                    label: Text(
                      hovering
                          ? s.shooterDropCreateGroup
                          : s.shooterCreateGroup,
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : hovering
              ? Padding(
                  padding: const EdgeInsets.all(12),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: Text(
                      s.shooterDropCreateGroup,
                      textAlign: TextAlign.center,
                      style: Theme.of(
                        context,
                      ).textTheme.labelMedium?.copyWith(color: c.orange),
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        );
      },
    );
  }

  Widget _keptKeysHint(List<({int slot, String name})> kept) {
    final s = shooterStrings(context);
    final c = AppColors.of(context);
    final isMac = Theme.of(context).platform == TargetPlatform.macOS;
    final text = s.shooterKeptKeysHint(
      kept
          .map((k) => '${shooterKeyLabel(k.slot, isMac: isMac)} ${k.name}')
          .join(s.shooterKeptKeysSeparator),
    );
    return Tooltip(
      message: text,
      child: Padding(
        key: const Key('shooter-kept-keys-hint'),
        padding: const EdgeInsets.fromLTRB(8, 0, 4, 6),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(
            context,
          ).textTheme.labelSmall?.copyWith(color: c.textTertiary),
        ),
      ),
    );
  }

  Widget _groupRow(
    JsonMap group,
    List<_WorkspaceClip> clips,
    bool enabled,
    bool compact,
    Set<String> currentIds, {
    bool showNudge = false,
    bool muted = false,
  }) {
    final s = shooterStrings(context);
    final c = AppColors.of(context);
    final id = group['id'];
    final personId = id as String?;
    final (canUp, canDown) = personId == null
        ? (false, false)
        : _nudgeState(personId);
    final keySlot = personId == null
        ? null
        : ref.read(shooterBindingsProvider).asData?.value[personId];
    final current = id == _currentId;
    final target = _choosing && _target != null && _target!['id'] == id;
    final canTarget = _choosing && enabled && !current;
    final picture = id == null
        ? null
        : clips
                  .where((clip) => !clip.referenceRejected)
                  .map((clip) => clip.crop)
                  .whereType<String>()
                  .firstOrNull ??
              group['reference_path'] as String?;
    final avatar = Icon(
      id == null ? Icons.person_search_outlined : Icons.person_outline,
      size: 16,
    );
    final row = Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        selected: _choosing ? target : current,
        child: TextButton(
          key: Key('shooter-workspace-group-${id ?? 'pending'}'),
          style:
              shooterActionStyle(
                context,
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 6 : 10,
                  vertical: 6,
                ),
              ).copyWith(
                foregroundColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.disabled) || muted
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
                  dimension: compact ? 18 : 25,
                  child: Icon(
                    target ? Icons.check_circle : Icons.radio_button_unchecked,
                    color: target ? c.orange : c.textSecondary,
                    size: 16,
                  ),
                ),
                SizedBox(width: compact ? 2 : 7),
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
                              gaplessPlayback: true,
                              errorBuilder: (_, _, _) => avatar,
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 7),
              ],
              if (keySlot != null) ...[
                Text(
                  shooterKeyLabel(
                    keySlot,
                    isMac: Theme.of(context).platform == TargetPlatform.macOS,
                  ),
                  style: Theme.of(
                    context,
                  ).textTheme.labelSmall?.copyWith(color: c.textSecondary),
                ),
                const SizedBox(width: 5),
              ],
              Expanded(
                child: Text(
                  _groupName(group),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              if (clips.isNotEmpty ||
                  personId == null ||
                  muted ||
                  widget.model.groups.any((g) => g['id'] == personId))
                Tooltip(
                  message: s.shooterClips(clips.length),
                  child: Text(
                    '${clips.length}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: muted ? c.textTertiary : null,
                    ),
                  ),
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
      child: DragTarget<Set<String>>(
        onWillAcceptWithDetails: (details) =>
            enabled &&
            !current &&
            !_renaming &&
            !_choosing &&
            details.data.any(currentIds.contains),
        onAcceptWithDetails: (details) =>
            _move(widget.model, group, details.data.where(currentIds.contains)),
        builder: (_, accepted, _) => DragTarget<String>(
          onWillAcceptWithDetails: (details) =>
              personId != null &&
              details.data != personId &&
              _orderClass(details.data) == _orderClass(personId) &&
              !(widget.model.roster != null && _orderClass(personId) == 2) &&
              enabled &&
              !_choosing,
          onAcceptWithDetails: (details) =>
              _reorderPerson(details.data, personId!),
          builder: (_, orderAccepted, _) => DecoratedBox(
            decoration: BoxDecoration(
              color: accepted.isNotEmpty || orderAccepted.isNotEmpty
                  ? c.orange.withValues(alpha: .19)
                  : null,
              border: accepted.isNotEmpty || orderAccepted.isNotEmpty
                  ? Border.all(color: c.orange, width: 2)
                  : null,
              borderRadius: shooterActionRadius,
            ),
            child: Row(
              children: [
                if (personId != null && !_choosing && enabled) ...[
                  Draggable<String>(
                    data: personId,
                    dragAnchorStrategy: pointerDragAnchorStrategy,
                    feedback: Material(
                      color: Colors.transparent,
                      child: Chip(label: Text(_groupName(group))),
                    ),
                    childWhenDragging: const SizedBox(width: 30, height: 30),
                    child: Tooltip(
                      message: context.bheText('拖动调整投篮人顺序'),
                      child: const Padding(
                        padding: EdgeInsets.only(left: 6, right: 4),
                        child: Icon(Icons.drag_handle, size: 18),
                      ),
                    ),
                  ),
                  if (showNudge)
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          style: const ButtonStyle(
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          padding: EdgeInsets.zero,
                          tooltip: context.bheText('上移'),
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints.tightFor(
                            width: 24,
                            height: 20,
                          ),
                          onPressed: canUp
                              ? () => _nudgePerson(personId, -1)
                              : null,
                          icon: const Icon(Icons.keyboard_arrow_up, size: 16),
                        ),
                        IconButton(
                          style: const ButtonStyle(
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          padding: EdgeInsets.zero,
                          tooltip: context.bheText('下移'),
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints.tightFor(
                            width: 24,
                            height: 20,
                          ),
                          onPressed: canDown
                              ? () => _nudgePerson(personId, 1)
                              : null,
                          icon: const Icon(Icons.keyboard_arrow_down, size: 16),
                        ),
                      ],
                    ),
                ],
                Expanded(child: row),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _groupHeader(
    ShooterGrouping model,
    JsonMap current,
    int count,
    ButtonStyle style,
    bool compact,
    List<_WorkspaceClip> clips,
  ) {
    final s = shooterStrings(context);
    if (_renaming) {
      final available = clips
          .where((clip) => clip.crop != null && !clip.referenceRejected)
          .take(16)
          .toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _ShooterNameEditor(
            initial: _groupName(current),
            fieldKey: const Key('shooter-workspace-name'),
            dense: true,
            enabled: model.editable,
            onSubmit: (name) => _rename(model, name, clips),
            builder: (field, submit) => Row(
              children: [
                Flexible(child: field),
                const SizedBox(width: 6),
                TextButton(
                  style: style,
                  onPressed: submit,
                  child: Text(s.save),
                ),
                IconButton(
                  tooltip: s.shooterCancel,
                  onPressed: model.busy ? null : _cancelRename,
                  icon: const Icon(Icons.close, size: 18),
                ),
              ],
            ),
          ),
          if (model.roster != null && _currentId != null) ...[
            Material(
              type: MaterialType.transparency,
              child: CheckboxListTile(
                key: const Key('shooter-remember-roster'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(s.shooterRememberOption),
                value: _rememberToRoster,
                onChanged: (value) => setState(() {
                  _rememberToRoster = value == true;
                  _referencePicks.clear();
                }),
              ),
            ),
            if (_rememberToRoster) ...[
              Text(
                available.isEmpty
                    ? s.shooterNoReferenceAvailable
                    : s.shooterReferencePickHint,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (model.members.isNotEmpty)
                DropdownButton<String?>(
                  key: const Key('shooter-remember-existing'),
                  isExpanded: true,
                  value: _existingRosterMemberId,
                  hint: Text(s.shooterRename),
                  items: [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text(s.shooterRememberCreateMember),
                    ),
                    for (final member in model.members)
                      DropdownMenuItem<String?>(
                        value: member['id'] as String,
                        child: Text('${member['name']}'),
                      ),
                  ],
                  onChanged: (value) =>
                      setState(() => _existingRosterMemberId = value),
                ),
              if (available.isNotEmpty) ...[
                const SizedBox(height: 6),
                SizedBox(
                  height: 96,
                  child: SingleChildScrollView(
                    key: const Key('shooter-remember-photos'),
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        for (final (index, clip) in available.indexed)
                          Padding(
                            padding: EdgeInsets.only(
                              right: index == available.length - 1 ? 0 : 8,
                            ),
                            child: _ReferencePhotoCard(
                              clip: clip,
                              index: index + 1,
                              selected: _referencePicks.contains(clip.id),
                              onTap: () => setState(() {
                                if (_referencePicks.contains(clip.id)) {
                                  _referencePicks.remove(clip.id);
                                } else if (_referencePicks.length < 2) {
                                  _referencePicks.add(clip.id);
                                }
                              }),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ],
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
                          _renaming = true;
                          _rememberToRoster = false;
                          _referencePicks.clear();
                          _existingRosterMemberId = null;
                        }),
                  icon: const Icon(Icons.edit_outlined, size: 17),
                ),
            ],
          ),
        ),
        if (_selecting && !_choosing && compact)
          IconButton(
            key: const Key('shooter-clear-selection'),
            tooltip: s.shooterClearSelection,
            icon: const Icon(Icons.deselect, size: 18),
            onPressed: model.editable && _picks.isNotEmpty
                ? _clearSelection
                : null,
          )
        else if (_selecting && !_choosing)
          TextButton(
            key: const Key('shooter-clear-selection'),
            style: style,
            onPressed: model.editable && _picks.isNotEmpty
                ? _clearSelection
                : null,
            child: Text(s.shooterClearSelection),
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
                  if (!_selecting) {
                    _picks.clear();
                    _anchor = null;
                  }
                }),
          child: Text(
            _selecting ? s.shooterDone : s.shooterWorkspaceSelect,
            style: compact ? const TextStyle(fontSize: 12) : null,
          ),
        ),
      ],
    );
  }

  Map<Object?, List<_WorkspaceClip>> _clipSections(
    List<_WorkspaceClip> clips, {
    required bool pending,
  }) {
    clips.sort((a, b) {
      final source = a.sourceNumber.compareTo(b.sourceNumber);
      if (source != 0) return source;
      final time = a.eventMs.compareTo(b.eventMs);
      return time == 0 ? a.id.compareTo(b.id) : time;
    });
    final sections = <Object?, List<_WorkspaceClip>>{};
    for (final clip in clips) {
      final key = pending ? (clip.batchPerson?['id']) : clip.sourceNumber;
      (sections[key] ??= []).add(clip);
    }
    final individual = sections.remove(null);
    if (individual != null) sections[null] = individual;
    return sections;
  }

  Widget _clipGrid(
    ShooterGrouping model,
    Map<Object?, List<_WorkspaceClip>> sections,
  ) {
    final s = shooterStrings(context);
    final showSuggestions = _currentId == null;
    final ordered = sections.values.expand((section) => section).toList();
    final orderedIds = [for (final clip in ordered) clip.id];
    final suggested = showSuggestions
        ? ordered.where((clip) => clip.suggestions.isNotEmpty).toList()
        : <_WorkspaceClip>[];
    final firstSuggestion = suggested.firstOrNull;
    final eligibleIds = orderedIds.toSet();
    return LayoutBuilder(
      builder: (context, bounds) {
        final c = AppColors.of(context);
        final width = bounds.maxWidth;
        final columns = ((width - 16) / 275).floor().clamp(1, 4);
        final inset = width < 460 ? 8.0 : 14.0;
        const gap = 12.0;
        final tileWidth = (width - 2 * inset - (columns - 1) * gap) / columns;
        final rows = [
          for (final section in sections.values)
            for (var start = 0; start < section.length; start += columns)
              section.sublist(
                start,
                (start + columns).clamp(0, section.length),
              ),
        ];
        final positions = {
          for (final (row, entries) in rows.indexed)
            for (final (column, clip) in entries.indexed)
              clip.id: (row, column),
        };
        void arrow(String id, int direction, bool horizontal) {
          if (horizontal) {
            final index = (orderedIds.indexOf(id) + direction).clamp(
              0,
              orderedIds.length - 1,
            );
            _focusCard(orderedIds[index], direction);
            return;
          }
          final (row, column) = positions[id]!;
          final target = rows[(row + direction).clamp(0, rows.length - 1)];
          _focusCard(target[column.clamp(0, target.length - 1)].id, direction);
        }

        return CustomScrollView(
          controller: _gridScroll,
          key: PageStorageKey('shooter-workspace-clips-$_currentId'),
          primary: false,
          scrollCacheExtent: const ScrollCacheExtent.pixels(0),
          slivers: [
            if (sections.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    s.shooterWorkspaceEmpty,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ),
            for (final MapEntry(key: sectionId, value: section)
                in sections.entries)
              SliverMainAxisGroup(
                slivers: [
                  PinnedHeaderSliver(
                    child: ColoredBox(
                      key: _headerKeys.putIfAbsent((
                        _currentId,
                        sectionId,
                      ), GlobalKey.new),
                      color: c.background,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(inset, 8, inset, 7),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                _currentId != null
                                    ? section.first.sourceLabel(s)
                                    : section.first.batchPerson == null
                                    ? s.shooterIndividual
                                    : s.shooterBatchTitle(
                                        shooterName(
                                          context,
                                          section.first.batchPerson!,
                                        ),
                                      ),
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
                            if (_currentId == null &&
                                section.first.batchPerson != null &&
                                !_selecting) ...[
                              const SizedBox(width: 8),
                              FilledButton(
                                key: Key(
                                  'shooter-batch-${section.first.batchPerson!['id']}',
                                ),
                                onPressed: model.editable
                                    ? () => _move(
                                        model,
                                        section.first.batchPerson!,
                                        section.map((clip) => clip.id),
                                      )
                                    : null,
                                style: shooterActionStyle(
                                  context,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                ),
                                child: Text(s.shooterBatchConfirm),
                              ),
                            ],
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
                            (tileWidth - 2 * _WorkspaceCard.inset) * 9 / 16 +
                            2 * _WorkspaceCard.inset +
                            32 +
                            (firstSuggestion == null
                                ? 0
                                : _WorkspaceCard.suggestionHeight),
                      ),
                      itemCount: section.length,
                      itemBuilder: (_, i) {
                        final clip = section[i];
                        final dragIds = _picks.contains(clip.id)
                            ? _picks.intersection(eligibleIds)
                            : {clip.id};
                        final card = _WorkspaceCard(
                          key: _cardKeys.putIfAbsent(
                            clip.id,
                            GlobalKey<_WorkspaceCardState>.new,
                          ),
                          onArrow: (direction, horizontal) =>
                              arrow(clip.id, direction, horizontal),
                          onFocused: () => _cursor = clip.id,
                          sectionHeader: _headerKeys[(_currentId, sectionId)]!,
                          clip: clip,
                          selecting: _selecting,
                          picked: _picks.contains(clip.id),
                          suggestions: !showSuggestions
                              ? const []
                              : clip.batchPerson != null
                              ? [clip.batchPerson!]
                              : clip.suggestions,
                          reserveSuggestions: firstSuggestion != null,
                          autofocusSuggestion:
                              !_renaming &&
                              identical(clip, firstSuggestion ?? ordered.first),
                          onConfirm: model.editable
                              ? (person) {
                                  final index = suggested.indexOf(clip);
                                  final currentIndex = ordered.indexOf(clip);
                                  final next =
                                      suggested.elementAtOrNull(index + 1) ??
                                      (index > 0
                                          ? suggested[index - 1]
                                          : null) ??
                                      ordered.elementAtOrNull(
                                        currentIndex + 1,
                                      ) ??
                                      (currentIndex > 0
                                          ? ordered[currentIndex - 1]
                                          : null);
                                  _confirmSuggestion(
                                    clip,
                                    model,
                                    person,
                                    next?.id,
                                    next != null &&
                                            ordered.indexOf(next) > currentIndex
                                        ? 1
                                        : -1,
                                  );
                                }
                              : null,
                          cachedCover: _cachedCover(clip),
                          onLoadCover: () => _loadCover(clip),
                          onPick: model.editable && !_choosing
                              ? () => _pick(clip.id, orderedIds)
                              : null,
                          onOpen: () => _preview(clip, model),
                        );
                        return Draggable<Set<String>>(
                          key: ValueKey(clip.id),
                          data: dragIds,
                          maxSimultaneousDrags:
                              model.editable && !_choosing && !_renaming
                              ? 1
                              : 0,
                          onDragStarted: () => setState(() {
                            _dragging = true;
                            if (_selecting && !_picks.contains(clip.id)) {
                              _picks
                                ..clear()
                                ..add(clip.id);
                              _anchor = clip.id;
                            }
                          }),
                          onDragEnd: (_) {
                            if (mounted) setState(() => _dragging = false);
                          },
                          dragAnchorStrategy: pointerDragAnchorStrategy,
                          feedback: Material(
                            color: Colors.transparent,
                            child: Chip(
                              avatar: const Icon(
                                Icons.drive_file_move_outline,
                                size: 18,
                              ),
                              label: Text(
                                s.shooterWorkspaceSelected(dragIds.length),
                                style: Theme.of(context).textTheme.labelLarge,
                              ),
                            ),
                          ),
                          childWhenDragging: Opacity(opacity: .42, child: card),
                          child: card,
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
    List<JsonMap> quickPeople,
    void Function(JsonMap person) assignTo,
  ) {
    final s = shooterStrings(context);
    final c = AppColors.of(context);
    final target = _target;
    final bindings = ref.watch(shooterBindingsProvider).asData?.value;
    final isMac = Theme.of(context).platform == TargetPlatform.macOS;
    // The row keeps its height while choosing a target or with nothing
    // checked, so the grid never jumps under the pointer.
    final quick = _selecting && quickPeople.isNotEmpty
        ? Visibility(
            visible: !_choosing,
            maintainSize: true,
            maintainState: true,
            maintainAnimation: true,
            child: SizedBox(
              key: const Key('shooter-quick-assign'),
              height: 34,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Text(
                        s.shooterQuickAssign,
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    ),
                  ),
                  for (final person in quickPeople)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Tooltip(
                        message: s.shooterQuickAssignTip(
                          shooterName(context, person),
                        ),
                        child: OutlinedButton(
                          key: Key('shooter-quick-${person['id']}'),
                          style:
                              shooterActionStyle(
                                context,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                              ).copyWith(
                                minimumSize: const WidgetStatePropertyAll(
                                  Size(0, 30),
                                ),
                                foregroundColor: WidgetStatePropertyAll(
                                  c.textPrimary,
                                ),
                                side: WidgetStatePropertyAll(
                                  BorderSide(color: c.borderStrong),
                                ),
                              ),
                          onPressed: model.manualEditable && count > 0
                              ? () => assignTo(person)
                              : null,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (bindings?[person['id']] case final slot?
                                  when shooterKeyLabel(
                                    slot,
                                    isMac: isMac,
                                  ).isNotEmpty) ...[
                                Text(
                                  shooterKeyLabel(slot, isMac: isMac),
                                  style: Theme.of(context).textTheme.labelSmall
                                      ?.copyWith(color: c.textSecondary),
                                ),
                                const SizedBox(width: 6),
                              ],
                              Text(shooterName(context, person)),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          )
        : null;
    final status = !_selecting
        ? _notice!
        : _choosing
        ? target == null
              ? s.shooterWorkspacePickTarget
              : s.shooterWorkspaceDestination(count, _groupName(target))
        : s.shooterWorkspaceSelected(count);
    final label = Semantics(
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
    );
    final actions = <Widget>[
      if (_selecting && !_choosing) ...[
        TextButton(
          style: style,
          onPressed: model.editable && count < ids.length
              ? () => _selectAll(ids)
              : null,
          child: Text(s.shooterSelectAll),
        ),
        TextButton(
          style: style,
          onPressed: model.editable && ids.isNotEmpty
              ? () => setState(() {
                  final complement = ids.difference(_picks);
                  _picks
                    ..clear()
                    ..addAll(complement);
                  _anchor = null;
                })
              : null,
          child: Text(s.shooterInvertSelection),
        ),
        Tooltip(
          message: s.reviewMarkNonShotTooltip,
          child: TextButton.icon(
            key: const Key('shooter-mark-non-shot'),
            style: style.copyWith(
              foregroundColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.disabled)
                    ? c.textTertiary
                    : c.textSecondary,
              ),
            ),
            onPressed: count == 0 || !model.editable
                ? null
                : () => unawaited(
                    _markNonShot(model, _picks.where(ids.contains), ids),
                  ),
            icon: const Icon(LucideIcons.trash2, size: 14),
            label: Text(
              s.reviewMarkNonShotShort(
                Theme.of(context).platform == TargetPlatform.macOS
                    ? '⌫ / ⇧X'
                    : 'Del / ⇧X',
              ),
            ),
          ),
        ),
      ],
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
                    unawaited(
                      _move(model, _target!, _picks.where(ids.contains)),
                    );
                  } else {
                    _beginChoosingTarget();
                  }
                },
          child: Text(
            _choosing ? s.shooterWorkspaceConfirm : s.shooterWorkspaceChange,
          ),
        )
      else if (_canUndoMove &&
          (_lastActionWasNonShot || model.data['can_undo'] == true))
        TextButton(
          key: const Key('shooter-workspace-undo'),
          style: style,
          onPressed: model.editable ? () => _undo(model) : null,
          child: Text(s.shooterUndo),
        ),
    ];
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.borderStrong)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (quick != null) ...[quick, const SizedBox(height: 6)],
          LayoutBuilder(
            builder: (context, bounds) {
              if (bounds.maxWidth < 760 && _selecting) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    label,
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerRight,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 6,
                          children: actions,
                        ),
                      ),
                    ),
                  ],
                );
              }
              return Row(
                spacing: 6,
                children: [
                  Expanded(child: label),
                  ...actions,
                ],
              );
            },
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
        ref.read(shooterExportScopeProvider.notifier).state = (
          active: true,
          ids: action == 'export-all' || _currentId == null
              ? null
              : {_currentId!},
        );
        await Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) => const Scaffold(
              body: SafeArea(child: ExportScreen(fromShooterGroups: true)),
            ),
          ),
        );
      case 'rerun':
        if (!await _confirmShooterRerun(context) ||
            !mounted ||
            !identical(ref.read(shooterGroupingProvider), model) ||
            !model.editable) {
          return;
        }
        widget.onRerun?.call();
      case 'rerun-full':
        if (!await _confirmShooterRerun(context, forceFull: true) ||
            !mounted ||
            !identical(ref.read(shooterGroupingProvider), model) ||
            !model.editable) {
          return;
        }
        (widget.onRerunFull ?? widget.onRerun)?.call();
      case 'undo':
        await _undo(model);
      case 'remove-group':
        final s = shooterStrings(context);
        final id = current['id'] as String;
        final name = _groupName(current);
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(s.shooterRemoveTitle(name)),
            content: Text(s.shooterRemoveImpact),
            actions: [
              TextButton(
                autofocus: true,
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(s.shooterCancel),
              ),
              FilledButton(
                key: const Key('shooter-remove-confirm'),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(s.shooterRemoveFromGame),
              ),
            ],
          ),
        );
        if (confirmed != true ||
            !mounted ||
            !model.editable ||
            !identical(ref.read(shooterGroupingProvider), model)) {
          return;
        }
        await model.edit({'op': 'remove_group', 'shooter_id': id});
        if (!mounted ||
            model.error != null ||
            !identical(ref.read(shooterGroupingProvider), model)) {
          return;
        }
        if (_currentId == id) _chooseGroup({'id': null});
        setState(() {
          _notice = s.shooterRemovedFromGame(name);
          _canUndoMove = true;
        });
      case 'merge':
        final reference = clips
            .where((clip) => clip.crop != null && !clip.referenceRejected)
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
    required this.onBack,
    required this.onHelp,
    required this.onRoster,
    required this.onSync,
  });

  final VoidCallback onRoster;
  final VoidCallback onSync;

  final ShooterGrouping model;
  final ProjectState project;
  final ValueChanged<String> onMenu;
  final bool choosing;
  final String? currentId;
  final VoidCallback onBack;
  final VoidCallback onHelp;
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
          TextButton.icon(
            key: const Key('shooter-workspace-back'),
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back, size: 18),
            label: Text(s.shooterBack),
          ),
          const SizedBox(width: 12),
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
          const SizedBox(width: 6),
          Tooltip(
            message: s.shooterRosterChipTip,
            child: TextButton.icon(
              key: const Key('shooter-workspace-roster'),
              style: shooterActionStyle(
                context,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              onPressed: model.manualEditable && !choosing ? onRoster : null,
              icon: const Icon(Icons.groups_outlined, size: 16),
              label: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 240),
                child: Text(
                  '${s.shooterRoster} · ${model.roster?['name'] ?? s.shooterNone}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
          if (model.unsyncedMembers.isNotEmpty)
            Tooltip(
              message: s.shooterRosterSyncTip(
                model.unsyncedMembers.length,
                '${model.roster?['name']}',
              ),
              child: TextButton.icon(
                key: const Key('shooter-roster-sync'),
                style: shooterActionStyle(
                  context,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ).copyWith(foregroundColor: WidgetStatePropertyAll(c.orange)),
                onPressed: model.editable && !choosing ? onSync : null,
                icon: const Icon(Icons.person_add_alt_1_outlined, size: 16),
                label: Text(
                  s.shooterRosterSyncLabel(model.unsyncedMembers.length),
                ),
              ),
            ),
          PopupMenuButton<String>(
            key: const Key('shooter-workspace-more'),
            tooltip: s.shooterOptions,
            enabled: model.editable && !choosing,
            onSelected: onMenu,
            itemBuilder: (_) => [
              if (current != null &&
                  (current['candidate_ids'] as List?)?.isEmpty != true)
                PopupMenuItem(
                  value: 'merge',
                  child: Text(
                    current['anonymous'] == true && model.members.isNotEmpty
                        ? s.shooterRosterPerson
                        : s.shooterMerge,
                  ),
                ),
              if (current != null &&
                  (current['candidate_ids'] as List?)?.isEmpty != true)
                PopupMenuItem(
                  value: 'export-group',
                  child: Text(s.shooterWorkspaceExportGroup),
                ),
              if (model.groups.isNotEmpty)
                PopupMenuItem(
                  value: 'export-all',
                  child: Text(s.shooterExport),
                ),
              if (current != null)
                PopupMenuItem(
                  value: 'remove-group',
                  child: Text(s.shooterRemoveFromGame),
                ),
              if (canRerun) ...[
                PopupMenuItem(
                  key: const Key('shooter-rerun'),
                  value: 'rerun',
                  child: Text(s.shooterRerun),
                ),
                PopupMenuItem(
                  key: const Key('shooter-rerun-full'),
                  value: 'rerun-full',
                  child: Text(s.shooterRerunFull),
                ),
              ],
              if (model.data['can_undo'] == true)
                PopupMenuItem(value: 'undo', child: Text(s.shooterUndo)),
            ],
            icon: const Icon(Icons.more_horiz, size: 20),
          ),
          IconButton(
            key: const Key('shooter-workspace-help'),
            tooltip: s.shooterHelp,
            onPressed: onHelp,
            icon: const Icon(Icons.help_outline, size: 20),
          ),
        ],
      ),
    );
  }
}

class _ReferencePhotoCard extends StatelessWidget {
  const _ReferencePhotoCard({
    required this.clip,
    required this.index,
    required this.selected,
    required this.onTap,
  });

  final _WorkspaceClip clip;
  final int index;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final s = shooterStrings(context);
    final label = '${s.shooterReferencePhotoLabel(index)} · ${clip.time}';
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: SizedBox(
          width: 76,
          height: 96,
          child: Material(
            color: c.surface2,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: shooterActionRadius,
              side: BorderSide(
                color: selected
                    ? c.orange
                    : c.textTertiary.withValues(alpha: .7),
                width: selected ? 2 : 1,
              ),
            ),
            child: InkWell(
              key: Key('shooter-remember-photo-${clip.id}'),
              onTap: onTap,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.file(
                    File(clip.crop!),
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.medium,
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, Colors.black54],
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(6, 12, 6, 5),
                        child: Text(
                          clip.time,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            height: 1.1,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 5,
                    right: 5,
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        color: selected ? c.orange : Colors.black54,
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(
                          color: selected ? c.onOrange : Colors.white70,
                          width: 1.2,
                        ),
                      ),
                      child: selected
                          ? Icon(Icons.check, size: 14, color: c.onOrange)
                          : null,
                    ),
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
  int? get shotPoints => candidateExplicitShotPoints(candidate);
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
  int? get durationMs => (video?['duration_ms'] as num?)?.toInt();
  bool get hasSource =>
      sourcePath?.isNotEmpty == true && video?['source_exists'] != false;
  String? get crop => assignment?['preview_path'] as String?;
  String? get fullCover => candidate['preview_path'] as String?;
  Rect? get shooterRect {
    final box = assignment?['bbox_xyxy'];
    final width = (video?['width'] as num?)?.toDouble() ?? 0;
    final height = (video?['height'] as num?)?.toDouble() ?? 0;
    if (box is! List ||
        box.length != 4 ||
        box.any((v) => v is! num) ||
        width <= 0 ||
        height <= 0) {
      return null;
    }
    final rect = Rect.fromLTRB(
      box[0] / width,
      box[1] / height,
      box[2] / width,
      box[3] / height,
    ).intersect(const Rect.fromLTWH(0, 0, 1, 1));
    return rect.isEmpty ? null : rect;
  }

  int get releaseMs =>
      math.max(0, (assignment?['frame_time_ms'] as num?)?.toInt() ?? eventMs);
  // Presentation only: show a batch action for a strong, distinct first suggestion.
  JsonMap? get batchPerson {
    final ranked = suggestions;
    if (ranked.isEmpty) return null;
    final top = ranked.first['similarity'] as num?;
    final runnerUp = ranked.length < 2 ? -1 : ranked[1]['similarity'] as num?;
    if (top == null || runnerUp == null || top < .80 || top - runnerUp < .10) {
      return null;
    }
    return ranked.first;
  }

  bool get referenceRejected => assignment?['reference_rejected'] == true;
  List<JsonMap> get suggestions => shooterRows(assignment?['suggestions']);
  String get time => _clipTime(candidate) ?? '0:00';

  String sourceLabelShort(BheLocalizations s) =>
      s.shooterWorkspaceVideo(sourceNumber);

  String sourceLabel(BheLocalizations s) {
    final path = sourcePath;
    final numbered = s.shooterWorkspaceVideo(sourceNumber);
    return path == null || path.isEmpty
        ? numbered
        : '$numbered · ${path.split(RegExp(r'[/\\]')).last}';
  }
}

class _WorkspaceCard extends StatefulWidget {
  static const inset = 8.0;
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
    this.cachedCover,
    required this.onLoadCover,
    required this.onOpen,
    required this.onFocused,
    required this.onPick,
    required this.onArrow,
    required this.sectionHeader,
  });

  final void Function(int direction, bool horizontal) onArrow;
  final VoidCallback onFocused;
  final GlobalKey sectionHeader;
  final VoidCallback? onPick;
  final _WorkspaceClip clip;
  final bool selecting;
  final bool picked;
  final List<JsonMap> suggestions;
  final bool reserveSuggestions;
  final bool autofocusSuggestion;
  final ValueChanged<JsonMap>? onConfirm;
  final String? cachedCover;
  final Future<String?>? Function()? onLoadCover;
  final VoidCallback onOpen;

  @override
  State<_WorkspaceCard> createState() => _WorkspaceCardState();
}

class _WorkspaceCardState extends State<_WorkspaceCard> {
  String? _cached;
  Future<String?>? _cover;
  final _focus = FocusNode(skipTraversal: true);
  final _hover = GlobalKey<_ShooterHoverPreviewState>();

  @override
  void initState() {
    super.initState();
    _loadVisibleCover();
  }

  @override
  void didUpdateWidget(covariant _WorkspaceCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cachedCover != widget.cachedCover ||
        oldWidget.clip.crop != widget.clip.crop ||
        oldWidget.clip.shooterRect != widget.clip.shooterRect ||
        oldWidget.clip.fullCover != widget.clip.fullCover ||
        oldWidget.clip.sourcePath != widget.clip.sourcePath ||
        oldWidget.clip.releaseMs != widget.clip.releaseMs ||
        oldWidget.clip.eventMs != widget.clip.eventMs ||
        oldWidget.clip.hasSource != widget.clip.hasSource ||
        oldWidget.clip.video?['id'] != widget.clip.video?['id']) {
      _loadVisibleCover();
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _loadVisibleCover() {
    // Constructed by the viewport's sliver, so unopened groups and distant rows never request frames.
    _cached = widget.cachedCover;
    _cover = _cached != null ? null : widget.onLoadCover?.call();
  }

  bool _showCard({bool scroll = false}) {
    final card = context.findRenderObject();
    if (card is! RenderBox || !card.hasSize) return false;
    final viewport = RenderAbstractViewport.of(card);
    final top = card.localToGlobal(Offset.zero, ancestor: viewport).dy;
    final header =
        widget.sectionHeader.currentContext?.findRenderObject() as RenderBox?;
    final visibleTop = header == null
        ? 0.0
        : header
              .localToGlobal(Offset(0, header.size.height), ancestor: viewport)
              .dy
              .clamp(
                0.0,
                math.max(0.0, viewport.paintBounds.bottom - card.size.height),
              );
    // A tall card can already fill the viewport in a short window. Keep its
    // position when toolbar actions return focus to it.
    if (top <= visibleTop &&
        top + card.size.height >= viewport.paintBounds.bottom - .5) {
      return true;
    }
    final overflow = top < visibleTop - .5
        ? top - visibleTop
        : top + card.size.height - viewport.paintBounds.bottom;
    if (top >= visibleTop - .5 && overflow <= .5) return true;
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
        onPressed: widget.onPick,
        style:
            TextButton.styleFrom(
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: const RoundedRectangleBorder(
                borderRadius: shooterActionRadius,
              ),
            ).copyWith(
              foregroundColor: WidgetStatePropertyAll(c.textPrimary),
              overlayColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.pressed)
                    ? (Theme.of(context).brightness == Brightness.dark
                          ? Colors.white.withValues(alpha: 0.08)
                          : Colors.black.withValues(alpha: 0.06))
                    : Colors.transparent,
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
                    _ShooterHoverPreview(
                      key: _hover,
                      focused: _focus.hasFocus,
                      pageActive: ModalRoute.isCurrentOf(context) == true,
                      onOpen: widget.onOpen,
                      clip: clip,
                      child: _cached != null
                          ? _WorkspaceCover(
                              path: _cached,
                              shooterRect: clip.shooterRect,
                              sourceSize: Size(
                                (clip.video?['width'] as num?)?.toDouble() ?? 0,
                                (clip.video?['height'] as num?)?.toDouble() ??
                                    0,
                              ),
                              missingSource: !clip.hasSource,
                            )
                          : FutureBuilder<String?>(
                              future: _cover,
                              builder: (_, shot) => _WorkspaceCover(
                                path: shot.data ?? clip.crop ?? clip.fullCover,
                                shooterRect: shot.data != null
                                    ? clip.shooterRect
                                    : null,
                                sourceSize: Size(
                                  (clip.video?['width'] as num?)?.toDouble() ??
                                      0,
                                  (clip.video?['height'] as num?)?.toDouble() ??
                                      0,
                                ),
                                missingSource: !clip.hasSource,
                              ),
                            ),
                    ),
                    if (clip.crop case final crop?)
                      Positioned(
                        bottom: 7,
                        left: 7,
                        child: _CropZoomBadge(
                          key: Key('shooter-zoom-${clip.id}'),
                          path: crop,
                        ),
                      ),
                    Positioned(
                      top: 7,
                      left: 7,
                      child: Semantics(
                        button: true,
                        checked: widget.picked,
                        label: s.shooterWorkspaceSelect,
                        child: InkWell(
                          key: Key('shooter-pick-${clip.id}'),
                          onTap: widget.onPick,
                          child: Container(
                            width: 21,
                            height: 21,
                            decoration: BoxDecoration(
                              color: widget.picked ? c.orange : Colors.black54,
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(
                                color: widget.picked
                                    ? c.orange
                                    : Colors.white70,
                              ),
                            ),
                            child: widget.picked
                                ? Icon(Icons.check, size: 15, color: c.onOrange)
                                : null,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 32,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          '${clip.sourceLabelShort(s)} · ${clip.time}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                      ),
                      if (clip.shotPoints case final int pts) ...[
                        const SizedBox(width: 6),
                        Container(
                          key: Key('shooter-card-points-${clip.id}'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: c.surface3,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: c.borderStrong),
                          ),
                          child: Text(
                            pts == 1
                                ? s.reviewPointsOneBadge
                                : s.reviewPointsThreeBadge,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  color: c.textSecondary,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    void confirm(JsonMap person) {
      if (_showCard()) widget.onConfirm?.call(person);
    }

    final Widget card;
    if (first == null) {
      card = widget.reserveSuggestions
          ? Padding(
              padding: const EdgeInsets.only(
                bottom: _WorkspaceCard.suggestionHeight,
              ),
              child: preview,
            )
          : preview;
    } else {
      card = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: preview),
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
                                  style: Theme.of(
                                    context,
                                  ).textTheme.labelMedium,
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
    }
    void confirmFirst() {
      if (first != null) confirm(first);
    }

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(
          LogicalKeyboardKey.space,
          includeRepeats: false,
        ): () =>
            _hover.currentState?.togglePlayback(),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
            widget.onArrow(-1, false),
        const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
            widget.onArrow(1, false),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            widget.onArrow(-1, true),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            widget.onArrow(1, true),
        const SingleActivator(LogicalKeyboardKey.enter, includeRepeats: false):
            confirmFirst,
        const SingleActivator(
          LogicalKeyboardKey.numpadEnter,
          includeRepeats: false,
        ): confirmFirst,
      },
      child: Focus(
        focusNode: _focus,
        autofocus: widget.autofocusSuggestion,
        includeSemantics: false,
        onFocusChange: (focused) {
          setState(() {});
          if (focused) {
            widget.onFocused();
            _revealAfterLayout();
          }
        },
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: widget.picked
                ? Color.alphaBlend(c.orange.withValues(alpha: .1), c.surface)
                : c.surface,
            borderRadius: shooterActionRadius,
            border: Border.all(
              color: _focus.hasFocus ? c.orange : c.borderStrong,
              width: _focus.hasFocus ? 2 : 1,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(_WorkspaceCard.inset),
            child: card,
          ),
        ),
      ),
    );
  }
}

class _WorkspaceCover extends StatefulWidget {
  const _WorkspaceCover({
    required this.path,
    required this.missingSource,
    this.shooterRect,
    this.sourceSize = Size.zero,
  });
  final Rect? shooterRect;
  final Size sourceSize;

  final String? path;
  final bool missingSource;

  @override
  State<_WorkspaceCover> createState() => _WorkspaceCoverState();
}

class _WorkspaceCoverState extends State<_WorkspaceCover> {
  String? _committedPath;
  Rect? _committedRect;
  Size _committedSize = Size.zero;
  (String, Rect?)? _pendingCommit;

  @override
  void didUpdateWidget(covariant _WorkspaceCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.path == null || widget.path!.isEmpty) {
      _committedPath = null;
      _committedRect = null;
      _committedSize = Size.zero;
      _pendingCommit = null;
    }
  }

  Widget _buildLayer(
    BuildContext context, {
    required String path,
    required Rect? rect,
    required Size sourceSize,
    required Widget placeholder,
    required bool hideUntilLoaded,
    required VoidCallback? onReady,
  }) {
    final image = Image.file(
      File(path),
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => placeholder,
      frameBuilder: (_, child, frame, _) {
        if (frame != null) {
          if (onReady != null) {
            final target = (path, rect);
            if (_pendingCommit != target) {
              _pendingCommit = target;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && _pendingCommit == target) {
                  _pendingCommit = null;
                  onReady();
                }
              });
            }
          } else {
            _committedPath = path;
            _committedRect = rect;
            _committedSize = sourceSize;
          }
        }
        if (hideUntilLoaded && frame == null) return const SizedBox.shrink();
        if (!hideUntilLoaded &&
            frame == null &&
            _committedPath == null &&
            rect == null) {
          return Stack(fit: StackFit.expand, children: [placeholder, child]);
        }
        return child;
      },
    );
    return rect == null
        ? image
        : FittedBox(
            fit: BoxFit.contain,
            child: ClipRect(
              child: Align(
                widthFactor: rect.width,
                heightFactor: rect.height,
                alignment: Alignment(
                  rect.width >= 1 ? 0 : 2 * rect.left / (1 - rect.width) - 1,
                  rect.height >= 1 ? 0 : 2 * rect.top / (1 - rect.height) - 1,
                ),
                child: SizedBox(
                  width: sourceSize.width,
                  height: sourceSize.height,
                  child: image,
                ),
              ),
            ),
          );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final placeholder = ColoredBox(
      color: c.surface3,
      child: Center(
        child: Icon(
          widget.missingSource
              ? Icons.videocam_off_outlined
              : Icons.image_outlined,
          color: c.textSecondary,
          size: 21,
        ),
      ),
    );
    final path = widget.path;
    if (path == null || path.isEmpty) return placeholder;
    final switchingGeometry =
        _committedPath != null && _committedRect != widget.shooterRect;
    return ColoredBox(
      color: c.surface3,
      child: switchingGeometry
          ? Stack(
              fit: StackFit.expand,
              children: [
                _buildLayer(
                  context,
                  path: _committedPath!,
                  rect: _committedRect,
                  sourceSize: _committedSize,
                  placeholder: placeholder,
                  hideUntilLoaded: false,
                  onReady: null,
                ),
                _buildLayer(
                  context,
                  path: path,
                  rect: widget.shooterRect,
                  sourceSize: widget.sourceSize,
                  placeholder: placeholder,
                  hideUntilLoaded: true,
                  onReady: () => setState(() {
                    _committedPath = path;
                    _committedRect = widget.shooterRect;
                    _committedSize = widget.sourceSize;
                  }),
                ),
              ],
            )
          : _buildLayer(
              context,
              path: path,
              rect: widget.shooterRect,
              sourceSize: widget.sourceSize,
              placeholder: placeholder,
              hideUntilLoaded: false,
              onReady: null,
            ),
    );
  }
}
