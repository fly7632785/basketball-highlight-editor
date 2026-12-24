part of 'shooter_controls.dart';

const _kNoRosterId = '__none__';

String _rosterKey(JsonMap r) => (r['id'] ?? 'legacy:${r['name']}').toString();

int _memberRefCount(JsonMap person) =>
    person['reference_count'] as int? ??
    (shooterRows(person['references']).isNotEmpty ||
            person['reference_path'] != null
        ? 1
        : 0);

int _rosterRefCount(JsonMap roster) => shooterRows(
  roster['members'],
).where((person) => _memberRefCount(person) > 0).length;

class _RosterPickerDialog extends StatefulWidget {
  const _RosterPickerDialog({
    required this.model,
    required this.strings,
    required this.imports,
    required this.initialRosters,
  });

  final ShooterGrouping model;
  final BheLocalizations strings;
  final Map<String, List<String>> imports;
  final List<JsonMap> initialRosters;

  @override
  State<_RosterPickerDialog> createState() => _RosterPickerDialogState();
}

class _RosterPickerDialogState extends State<_RosterPickerDialog> {
  final _searchController = TextEditingController();
  final _addMemberController = TextEditingController();
  String _query = '';
  late String _viewingKey = _activeKey;
  String? _inlineError;
  bool _mutating = false;
  late List<JsonMap> _rosters = _buildRosters();

  String get _activeKey =>
      widget.model.data['roster_id']?.toString() ?? _kNoRosterId;

  bool get _hasNamed => widget.model.groups.any((g) => g['anonymous'] != true);

  List<JsonMap> _buildRosters() => [
    ...widget.model.rosters,
    for (final legacy in widget.initialRosters)
      if (legacy['id'] == null &&
          !widget.model.rosters.any((r) => r['name'] == legacy['name']))
        legacy,
  ];

  void _syncFromModel() {
    _rosters = _buildRosters();
    final stillExists =
        _viewingKey == _kNoRosterId ||
        _rosters.any((r) => _rosterKey(r) == _viewingKey);
    if (!stillExists) {
      _viewingKey = _activeKey;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _addMemberController.dispose();
    super.dispose();
  }

  List<JsonMap> _filteredRosters() {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _rosters;
    return _rosters.where((r) {
      final name = '${r['name']}'.toLowerCase();
      if (name.contains(q)) return true;
      return shooterRows(
        r['members'],
      ).any((p) => '${p['name']}'.toLowerCase().contains(q));
    }).toList();
  }

  JsonMap? _viewingRoster() =>
      _rosters.where((r) => _rosterKey(r) == _viewingKey).firstOrNull;

  Future<void> _applyEdit(
    JsonMap payload, {
    String? duplicateMessage,
    VoidCallback? onSuccess,
  }) async {
    if (_mutating) return;
    setState(() {
      _mutating = true;
      _inlineError = null;
    });
    await widget.model.edit(payload, allowWhileRunning: true);
    if (!mounted) return;
    final err = widget.model.error;
    if (err != null && !widget.model.needsReload) {
      widget.model.clearError();
    }
    setState(() {
      _mutating = false;
      _syncFromModel();
      if (err != null) {
        final msg = '$err';
        _inlineError =
            duplicateMessage != null &&
                (msg.contains('ROSTER_NAME_CONFLICT') || msg.contains('同名'))
            ? duplicateMessage
            : _friendlyRosterError(widget.strings, err);
      } else {
        onSuccess?.call();
      }
    });
  }

  Future<void> _addMember(JsonMap roster) async {
    final rid = roster['id'] as String?;
    final name = _addMemberController.text.trim();
    if (rid == null || name.isEmpty || _mutating) return;
    final members = shooterRows(roster['members']);
    if (members.any(
      (p) => '${p['name']}'.trim().toLowerCase() == name.toLowerCase(),
    )) {
      setState(
        () => _inlineError = widget.strings.shooterRosterDuplicateMember(name),
      );
      return;
    }
    await _applyEdit(
      {'op': 'add_roster_member', 'roster_id': rid, 'name': name},
      duplicateMessage: widget.strings.shooterRosterDuplicateMember(name),
      onSuccess: _addMemberController.clear,
    );
  }

  Future<void> _renameRoster(JsonMap roster) async {
    final rid = roster['id'] as String?;
    if (rid == null) return;
    final controller = TextEditingController(text: '${roster['name']}');
    final nextName = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final canSave = controller.text.trim().isNotEmpty;
          return AlertDialog(
            title: Text(widget.strings.shooterRosterRename),
            content: TextField(
              key: const Key('shooter-roster-rename-input'),
              controller: controller,
              autofocus: true,
              decoration: InputDecoration(
                labelText: widget.strings.shooterNewRosterName,
              ),
              onChanged: (_) => setDialogState(() {}),
              onSubmitted: (v) {
                if (v.trim().isNotEmpty) Navigator.pop(ctx, v.trim());
              },
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(widget.strings.shooterCancel),
              ),
              FilledButton(
                key: const Key('shooter-roster-rename-confirm'),
                onPressed: canSave
                    ? () => Navigator.pop(ctx, controller.text.trim())
                    : null,
                child: Text(widget.strings.save),
              ),
            ],
          );
        },
      ),
    );
    controller.dispose();
    if (!mounted || nextName == null || nextName.isEmpty) return;
    if (nextName == '${roster['name']}') return;
    await _applyEdit({
      'op': 'rename_roster',
      'roster_id': rid,
      'name': nextName,
    });
  }

  Future<void> _deleteRoster(JsonMap roster) async {
    final rid = roster['id'] as String?;
    if (rid == null) return;
    final name = '${roster['name']}';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(widget.strings.shooterRosterDelete),
        content: Text(widget.strings.shooterRosterDeleteBody(name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(widget.strings.shooterCancel),
          ),
          FilledButton(
            key: const Key('shooter-roster-delete-confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.of(ctx).error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(widget.strings.shooterRosterDelete),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await _applyEdit({'op': 'delete_roster', 'roster_id': rid});
  }

  Future<bool> _confirmDestructive({
    required String title,
    required String body,
    required String action,
    required Key confirmKey,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(widget.strings.shooterCancel),
          ),
          FilledButton(
            key: confirmKey,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.of(ctx).error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return mounted && confirmed == true;
  }

  Future<void> _removeMember(String rid, JsonMap person) async {
    final s = widget.strings;
    final confirmed = await _confirmDestructive(
      title: s.shooterRosterRemoveMemberTitle(shooterName(context, person)),
      body: s.shooterRosterRemoveMemberBody,
      action: s.shooterRosterRemoveAction,
      confirmKey: const Key('shooter-roster-remove-confirm'),
    );
    if (!confirmed) return;
    await _applyEdit({
      'op': 'remove_roster_member',
      'roster_id': rid,
      'shooter_id': person['id'],
    });
  }

  Future<void> _deleteReference(JsonMap person, JsonMap photo) async {
    final s = widget.strings;
    final confirmed = await _confirmDestructive(
      title: s.shooterDeleteReferenceTitle,
      body: s.shooterDeleteReferenceBody,
      action: s.shooterDeleteAction,
      confirmKey: const Key('shooter-delete-reference-confirm'),
    );
    if (!confirmed) return;
    await _applyEdit({
      'op': 'delete_reference',
      'shooter_id': person['id'],
      'project_id': photo['project_id'],
      'candidate_id': photo['candidate_id'],
    });
  }

  Future<void> _openCreate({bool fromCurrentNamed = false}) async {
    final create = await _newRosterDialog(
      context,
      widget.strings,
      hasNamed: _hasNamed,
      fromCurrentNamed: fromCurrentNamed,
    );
    if (mounted && create != null) {
      Navigator.pop(context, create);
    }
  }

  void _confirmSelection() {
    if (_viewingKey == _activeKey) {
      Navigator.pop(context);
      return;
    }
    if (_viewingKey == _kNoRosterId) {
      Navigator.pop(context, {'op': 'select_roster', 'roster_id': null});
      return;
    }
    final r = _viewingRoster();
    if (r == null) {
      Navigator.pop(context);
      return;
    }
    Navigator.pop(context, {
      'op': 'select_roster',
      if (!widget.imports.containsKey(r['name']))
        'roster_id': r['id']
      else ...{
        'roster_name': r['name'],
        'members': widget.imports[r['name']],
      },
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final s = widget.strings;
    final theme = Theme.of(context);
    final isMac = theme.platform == TargetPlatform.macOS;
    final viewingRoster = _viewingRoster();
    final isActiveView = _viewingKey == _activeKey;
    final filtered = _filteredRosters();

    Widget activeBadge() => Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: c.goal.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: c.goal.withValues(alpha: 0.30)),
      ),
      child: Text(
        s.shooterRosterActiveBadge,
        style: theme.textTheme.labelSmall?.copyWith(
          color: c.goal,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );

    Widget buildHeader() => Container(
      padding: const EdgeInsets.fromLTRB(20, 15, 14, 13),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.border)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.shooterRosterDialogTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: c.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  s.shooterRosterDialogSubtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: c.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            key: const Key('shooter-roster-close'),
            tooltip: s.shooterClose,
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints.tightFor(width: 28, height: 28),
            padding: EdgeInsets.zero,
            onPressed: () => Navigator.pop(context),
            icon: Icon(Icons.close, size: 17, color: c.textSecondary),
          ),
        ],
      ),
    );

    Widget rosterRow({
      required Key key,
      required String title,
      required String subtitle,
      required bool viewing,
      required bool active,
      required VoidCallback onTap,
    }) => Material(
      color: viewing
          ? c.orangeFill.withValues(alpha: 0.12)
          : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(7),
        side: BorderSide(
          color: viewing
              ? c.orangeFill.withValues(alpha: 0.42)
              : Colors.transparent,
        ),
      ),
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(7),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: c.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (active) ...[const SizedBox(width: 6), activeBadge()],
                ],
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: c.textTertiary,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    Widget buildLeftPane({required bool stacked}) => Container(
      width: stacked ? double.infinity : 244,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.background,
        border: stacked
            ? Border(bottom: BorderSide(color: c.border))
            : Border(right: BorderSide(color: c.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 36,
            child: TextField(
              key: const Key('shooter-roster-search'),
              controller: _searchController,
              maxLines: 1,
              textAlignVertical: TextAlignVertical.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: c.textPrimary,
                fontSize: 12.5,
              ),
              decoration: InputDecoration(
                hintText: s.shooterRosterSearchPlaceholder,
                hintStyle: theme.textTheme.bodySmall?.copyWith(
                  color: c.textTertiary,
                  fontSize: 12,
                ),
                filled: true,
                fillColor: c.surface2,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 0,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(6),
                  borderSide: BorderSide(color: c.borderStrong),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(6),
                  borderSide: BorderSide(color: c.borderStrong),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(6),
                  borderSide: BorderSide(color: c.orangeFill),
                ),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  s.shooterRosterSavedSection,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: c.textTertiary,
                    fontSize: 11,
                  ),
                ),
                Text(
                  s.shooterRosterCount(_rosters.length),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: c.textTertiary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          if (stacked)
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 92),
              child: _buildRosterList(filtered, rosterRow, c, s),
            )
          else
            Expanded(child: _buildRosterList(filtered, rosterRow, c, s)),
          Divider(height: 16, thickness: 1, color: c.border),
          rosterRow(
            key: const Key('shooter-roster-item-none'),
            title: s.shooterRosterNoneTitle,
            subtitle: s.shooterRosterNoneMeta,
            viewing: _viewingKey == _kNoRosterId,
            active: _activeKey == _kNoRosterId,
            onTap: () => setState(() {
              _viewingKey = _kNoRosterId;
              _inlineError = null;
            }),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 32,
            child: OutlinedButton(
              key: const Key('shooter-roster-create'),
              style: OutlinedButton.styleFrom(
                foregroundColor: c.textPrimary,
                backgroundColor: c.surface,
                side: BorderSide(color: c.borderStrong),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(7),
                ),
                textStyle: theme.textTheme.labelMedium?.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              onPressed: _mutating ? null : _openCreate,
              child: Text(
                s.shooterRosterNewButton,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ),
    );

    Widget buildNoneDetail() => Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  s.shooterRosterNoneDetailTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: c.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (isActiveView) ...[const SizedBox(width: 8), activeBadge()],
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: c.surface2.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: c.border),
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      s.shooterRosterNoneLead,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: c.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      s.shooterRosterNoneBody1,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: c.textSecondary,
                        fontSize: 12.5,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      s.shooterRosterNoneBody2,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: c.textSecondary,
                        fontSize: 12.5,
                        height: 1.5,
                      ),
                    ),
                    if (_hasNamed) ...[
                      const SizedBox(height: 14),
                      OutlinedButton(
                        key: const Key('shooter-roster-save-named'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: c.textPrimary,
                          side: BorderSide(color: c.borderStrong),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(7),
                          ),
                        ),
                        onPressed: _mutating
                            ? null
                            : () => _openCreate(fromCurrentNamed: true),
                        child: Text(s.shooterSaveNamedAsRoster),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );

    Widget buildRosterDetail(JsonMap roster) {
      final rid = roster['id'] as String?;
      final rosterName = '${roster['name']}';
      final members = shooterRows(roster['members']);
      final refCount = _rosterRefCount(roster);
      final unsynced = isActiveView ? widget.model.unsyncedMembers : const [];
      final activeSlots = isActiveView
          ? ProviderScope.containerOf(
              context,
            ).read(shooterBindingsProvider).asData?.value
          : null;

      return Container(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Text(
                        rosterName,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: c.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (isActiveView) activeBadge(),
                      Text(
                        s.shooterRosterDetailCount(members.length, refCount),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: c.textTertiary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                if (rid != null)
                  PopupMenuButton<String>(
                    key: const Key('shooter-roster-manage'),
                    enabled: !_mutating,
                    tooltip: s.shooterRosterManage,
                    onSelected: (action) {
                      if (action == 'rename') {
                        unawaited(_renameRoster(roster));
                      } else if (action == 'delete') {
                        unawaited(_deleteRoster(roster));
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        value: 'rename',
                        key: const Key('shooter-roster-manage-rename'),
                        child: Text(s.shooterRosterRename),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        key: const Key('shooter-roster-manage-delete'),
                        child: Text(
                          s.shooterRosterDelete,
                          style: TextStyle(color: c.error),
                        ),
                      ),
                    ],
                    child: Container(
                      height: 26,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        color: c.surface2,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: c.borderStrong),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            s.shooterRosterManage,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: c.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            Icons.keyboard_arrow_down,
                            size: 14,
                            color: c.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            if (unsynced.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                key: const Key('shooter-roster-sync-banner'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: c.orangeFill.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: c.orangeFill.withValues(alpha: 0.28),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        s.shooterRosterUnsyncedBanner(
                          unsynced.length,
                          rosterName,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: c.textPrimary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      key: const Key('shooter-roster-dialog-sync'),
                      style: TextButton.styleFrom(
                        backgroundColor: c.orangeFill.withValues(alpha: 0.18),
                        foregroundColor: c.orange,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        minimumSize: const Size(0, 26),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(5),
                        ),
                        textStyle: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onPressed: _mutating
                          ? null
                          : () => _applyEdit({'op': 'sync_roster_members'}),
                      child: Text(s.shooterRosterSyncOneClick),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            Expanded(
              child: members.isEmpty
                  ? Center(
                      child: Text(
                        s.shooterRosterMembersEmpty,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: c.textTertiary,
                          fontSize: 12,
                        ),
                      ),
                    )
                  : ListView.separated(
                      itemCount: members.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 5),
                      itemBuilder: (ctx, index) {
                        final person = members[index];
                        final pid = person['id'] as String?;
                        final refs = shooterRows(person['references']);
                        final count = _memberRefCount(person);
                        final slot = pid != null && activeSlots != null
                            ? activeSlots[pid]
                            : index;
                        final label = slot != null
                            ? shooterKeyLabel(slot, isMac: isMac)
                            : '';
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: c.surface2.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(7),
                            border: Border.all(color: c.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 22,
                                    height: 22,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: c.surface3,
                                      borderRadius: BorderRadius.circular(5),
                                      border: Border.all(color: c.borderStrong),
                                    ),
                                    child: Text(
                                      label.isEmpty ? '—' : label,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: c.textPrimary,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ),
                                  const SizedBox(width: 9),
                                  Expanded(
                                    child: Text(
                                      shooterName(ctx, person),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: c.textPrimary,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                          ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: count > 0
                                          ? c.goal
                                          : c.textTertiary.withValues(
                                              alpha: 0.55,
                                            ),
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    count > 0
                                        ? s.shooterReferenceCount(count)
                                        : s.shooterNoReference,
                                    maxLines: 1,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: count > 0
                                          ? c.goal
                                          : c.textTertiary,
                                      fontSize: 11,
                                    ),
                                  ),
                                  if (rid != null && pid != null) ...[
                                    const SizedBox(width: 4),
                                    IconButton(
                                      key: Key('shooter-roster-remove-$pid'),
                                      tooltip: s.shooterRosterRemoveMember,
                                      visualDensity: VisualDensity.compact,
                                      padding: EdgeInsets.zero,
                                      constraints:
                                          const BoxConstraints.tightFor(
                                            width: 24,
                                            height: 24,
                                          ),
                                      onPressed: _mutating
                                          ? null
                                          : () => _removeMember(rid, person),
                                      icon: Icon(
                                        Icons.close,
                                        size: 14,
                                        color: c.textTertiary,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              if (refs.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                SizedBox(
                                  height: 76,
                                  child: ListView(
                                    scrollDirection: Axis.horizontal,
                                    children: [
                                      for (final photo in refs)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            right: 8,
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              ShooterPhoto(
                                                key: Key(
                                                  "shooter-roster-photo-${person['id']}-${photo['candidate_id']}",
                                                ),
                                                path: photo['path'],
                                                label: shooterName(ctx, person),
                                                strings: s,
                                                height: 68,
                                              ),
                                              IconButton(
                                                key: Key(
                                                  'shooter-delete-reference-${person['id']}-${photo['candidate_id']}',
                                                ),
                                                tooltip:
                                                    s.shooterDeleteReference,
                                                icon: const Icon(
                                                  Icons.delete_outline,
                                                  size: 16,
                                                ),
                                                onPressed: _mutating
                                                    ? null
                                                    : () => _deleteReference(
                                                        person,
                                                        photo,
                                                      ),
                                              ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),
            ),
            if (_inlineError != null) ...[
              const SizedBox(height: 6),
              Text(
                _inlineError!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(color: c.error),
              ),
            ],
            if (rid != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 36,
                      child: TextField(
                        key: const Key('shooter-roster-add-input'),
                        controller: _addMemberController,
                        maxLines: 1,
                        textAlignVertical: TextAlignVertical.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: c.textPrimary,
                          fontSize: 12.5,
                        ),
                        decoration: InputDecoration(
                          hintText: s.shooterRosterAddPlaceholder(rosterName),
                          hintStyle: theme.textTheme.bodySmall?.copyWith(
                            color: c.textTertiary,
                            fontSize: 12,
                          ),
                          filled: true,
                          fillColor: c.background,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 0,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6),
                            borderSide: BorderSide(color: c.borderStrong),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6),
                            borderSide: BorderSide(color: c.borderStrong),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6),
                            borderSide: BorderSide(color: c.orangeFill),
                          ),
                        ),
                        onSubmitted: (_) => unawaited(_addMember(roster)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 36,
                    child: OutlinedButton(
                      key: const Key('shooter-roster-add-button'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: c.textPrimary,
                        backgroundColor: c.surface2,
                        side: BorderSide(color: c.borderStrong),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                        ),
                        textStyle: theme.textTheme.labelMedium?.copyWith(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      onPressed: _mutating ? null : () => _addMember(roster),
                      child: Text(s.shooterRosterAddButton),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      );
    }

    final primaryLabel = isActiveView
        ? s.shooterRosterDone
        : _viewingKey == _kNoRosterId
        ? s.shooterRosterClearSelection
        : s.shooterRosterSwitchTo('${viewingRoster?['name'] ?? ''}');

    Widget buildFooter() => Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
      decoration: BoxDecoration(
        color: c.background,
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              s.shooterRosterFooterTip,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: c.textTertiary,
                fontSize: 11.5,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 32,
                child: OutlinedButton(
                  key: const Key('shooter-roster-cancel'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: c.textSecondary,
                    side: BorderSide(color: c.borderStrong),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(7),
                    ),
                    textStyle: theme.textTheme.labelMedium?.copyWith(
                      fontSize: 12.5,
                    ),
                  ),
                  onPressed: () => Navigator.pop(context),
                  child: Text(s.shooterCancel),
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 240),
                child: SizedBox(
                  height: 32,
                  child: FilledButton(
                    key: const Key('shooter-roster-apply'),
                    style: FilledButton.styleFrom(
                      backgroundColor: isActiveView ? c.surface3 : c.orangeFill,
                      foregroundColor: isActiveView
                          ? c.textPrimary
                          : c.onOrange,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(7),
                      ),
                      textStyle: theme.textTheme.labelMedium?.copyWith(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onPressed: _mutating ? null : _confirmSelection,
                    child: Text(
                      primaryLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return Dialog(
      key: const Key('shooter-roster-dialog'),
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.all(20),
      constraints: const BoxConstraints(minWidth: 280, maxWidth: 740),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: c.borderStrong),
      ),
      child: LayoutBuilder(
        builder: (context, bounds) {
          final stacked = bounds.maxWidth < 560;
          final targetWidth = stacked ? bounds.maxWidth : 740.0;
          final maxH = stacked ? bounds.maxHeight : 520.0;
          final targetHeight = bounds.maxHeight.clamp(360.0, maxH).toDouble();
          return SizedBox(
            width: targetWidth.clamp(300.0, 740.0).toDouble(),
            height: targetHeight,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                buildHeader(),
                Expanded(
                  child: stacked
                      ? SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              buildLeftPane(stacked: true),
                              SizedBox(
                                height: 320,
                                child: viewingRoster == null
                                    ? buildNoneDetail()
                                    : buildRosterDetail(viewingRoster),
                              ),
                            ],
                          ),
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            buildLeftPane(stacked: false),
                            Expanded(
                              child: viewingRoster == null
                                  ? buildNoneDetail()
                                  : buildRosterDetail(viewingRoster),
                            ),
                          ],
                        ),
                ),
                buildFooter(),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildRosterList(
    List<JsonMap> filtered,
    Widget Function({
      required Key key,
      required String title,
      required String subtitle,
      required bool viewing,
      required bool active,
      required VoidCallback onTap,
    })
    rosterRow,
    AppColors c,
    BheLocalizations s,
  ) {
    if (filtered.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
        child: Text(
          _query.trim().isEmpty
              ? s.shooterRosterEmptyList
              : s.shooterRosterSearchEmpty,
          key: const Key('shooter-roster-list-empty'),
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: c.textTertiary, fontSize: 12),
        ),
      );
    }
    return ListView.separated(
      itemCount: filtered.length,
      separatorBuilder: (_, _) => const SizedBox(height: 4),
      itemBuilder: (_, index) {
        final r = filtered[index];
        final rKey = _rosterKey(r);
        final count = shooterRows(r['members']).length;
        final refs = _rosterRefCount(r);
        return rosterRow(
          key: Key('shooter-roster-item-$rKey'),
          title: '${r['name']}',
          subtitle: refs > 0
              ? s.shooterRosterMetaWithRefs(count, refs)
              : s.shooterRosterMetaNoRefs(count),
          viewing: _viewingKey == rKey,
          active: _activeKey == rKey,
          onTap: () => setState(() {
            _viewingKey = rKey;
            _inlineError = null;
          }),
        );
      },
    );
  }
}
