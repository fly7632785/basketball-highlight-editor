part of 'shooter_controls.dart';

/// One thing that looks like a named player of this game: an unnamed group
/// or a single pending clip. [candidateIds] is what an assignment would move.
class ShooterLikeItem {
  const ShooterLikeItem({
    required this.key,
    required this.candidateIds,
    required this.crop,
    required this.label,
    required this.isGroup,
    required this.previewId,
  });

  final String key;
  final List<String> candidateIds;
  final String? crop;
  final String label;
  final bool isGroup;
  final String previewId;
}

class ShooterLikeness {
  const ShooterLikeness(this.person, this.items);

  final JsonMap person;
  final List<ShooterLikeItem> items;

  String get id => person['id'] as String;
  Iterable<ShooterLikeItem> get groups => items.where((i) => i.isGroup);
  Iterable<ShooterLikeItem> get clips => items.where((i) => !i.isGroup);
  int get groupClipCount =>
      groups.fold(0, (sum, item) => sum + item.candidateIds.length);
}

const _likeMinScore = .6;

/// Reads the snapshot only: the engine already ranks this game's live
/// appearance, so no recognition runs here.
List<ShooterLikeness> shooterLikenesses(
  ShooterGrouping model, {
  required List<JsonMap> candidates,
  String Function(JsonMap candidate)? label,
  String? onlyPersonId,
}) {
  final byId = {for (final c in candidates) c['id'] as String: c};
  final eligible = {
    for (final c in candidates)
      if (shooterEligible(c, scope: model.scope)) c['id'] as String,
  };
  final people = <String, JsonMap>{
    for (final g in model.groups) g['id'] as String: g,
    for (final p in model.members) p['id'] as String: p,
  };
  final assignments = {
    for (final a in model.assignments) a['candidate_id'] as String: a,
  };
  String? cropOf(Iterable<String> ids) {
    for (final id in ids) {
      final a = assignments[id];
      final path = a?['preview_path'];
      if (path is String && a?['reference_rejected'] != true) return path;
    }
    return null;
  }

  String timeOf(String id) {
    final candidate = byId[id];
    if (candidate == null) return '';
    return label?.call(candidate) ?? _clipTime(candidate) ?? '';
  }

  final result = <String, List<ShooterLikeItem>>{};
  final names = <String, JsonMap>{};
  for (final suggestion in shooterRows(model.data['group_suggestions'])) {
    final gid = suggestion['source_group_id'];
    final tid = suggestion['target_shooter_id'];
    if (gid is! String || tid is! String) continue;
    final group = model.groups.where((g) => g['id'] == gid).firstOrNull;
    if (group == null || group['anonymous'] != true) continue;
    final ids = [
      for (final id in (group['candidate_ids'] as List? ?? const []))
        if (id is String) id,
    ];
    if (ids.isEmpty) continue;
    names[tid] = people[tid] ?? {'id': tid, 'name': suggestion['target_name']};
    (result[tid] ??= []).add(
      ShooterLikeItem(
        key: 'g:$gid',
        candidateIds: ids,
        crop: cropOf(ids),
        label: '',
        isGroup: true,
        previewId: ids.first,
      ),
    );
  }
  final pending = [
    for (final a in model.assignments)
      if (a['shooter_id'] == null && eligible.contains(a['candidate_id'])) a,
  ];
  pending.sort(
    (a, b) => ((byId[a['candidate_id']]?['event_time_ms'] as num?) ?? 0)
        .compareTo((byId[b['candidate_id']]?['event_time_ms'] as num?) ?? 0),
  );
  for (final a in pending) {
    final top = shooterRows(a['suggestions']).firstOrNull;
    final score =
        ((top?['score'] ?? top?['similarity']) as num?)?.toDouble() ?? 0;
    final sid = top?['shooter_id'] ?? top?['id'];
    if (top == null || sid is! String || score < _likeMinScore) continue;
    final id = a['candidate_id'] as String;
    names.putIfAbsent(
      sid,
      () => people[sid] ?? {'id': sid, 'name': top['name']},
    );
    (result[sid] ??= []).add(
      ShooterLikeItem(
        key: 'c:$id',
        candidateIds: [id],
        crop: a['preview_path'] as String?,
        label: timeOf(id),
        isGroup: false,
        previewId: id,
      ),
    );
  }
  final out = [
    for (final entry in result.entries)
      if (onlyPersonId == null || entry.key == onlyPersonId)
        ShooterLikeness(names[entry.key]!, entry.value),
  ];
  int weight(ShooterLikeness l) => l.groupClipCount + l.clips.length;
  out.sort((a, b) => weight(b).compareTo(weight(a)));
  return out;
}

String shooterLikenessSignature(List<ShooterLikeness> likenesses) => [
  for (final l in likenesses) '${l.id}:${l.items.map((i) => i.key).join(',')}',
].join('|');

/// A single compact line above the workspace. It never blocks anything:
/// dismiss it, or open the check list and assign in one step.
class ShooterLikenessBar extends StatelessWidget {
  const ShooterLikenessBar({
    super.key,
    required this.likenesses,
    required this.expanded,
    required this.onToggle,
    required this.onDismiss,
  });

  final List<ShooterLikeness> likenesses;
  final bool expanded;
  final VoidCallback onToggle;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final s = shooterStrings(context);
    final c = AppColors.of(context);
    final first = likenesses.first;
    final name = shooterName(context, first.person);
    final groups = first.groups.length;
    final clips = first.clips.length;
    final text = groups > 0 && clips > 0
        ? s.shooterLikeBoth(groups, clips, name)
        : groups > 0
        ? s.shooterLikeGroupsOnly(groups, first.groupClipCount, name)
        : s.shooterLikeClipsOnly(clips, name);
    final more = likenesses.length - 1;
    return Container(
      key: const Key('shooter-like-bar'),
      width: double.infinity,
      color: Color.alphaBlend(c.orange.withValues(alpha: .09), c.surface),
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
      child: Row(
        children: [
          Icon(Icons.auto_awesome, size: 15, color: c.orange),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              more > 0 ? '$text · ${s.shooterLikeMore(more)}' : text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: c.textPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            key: const Key('shooter-like-open'),
            style:
                shooterActionStyle(
                  context,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ).copyWith(
                  minimumSize: const WidgetStatePropertyAll(Size(0, 30)),
                  foregroundColor: WidgetStatePropertyAll(c.orange),
                ),
            onPressed: onToggle,
            child: Text(expanded ? s.shooterLikeCollapse : s.shooterLikeReview),
          ),
          IconButton(
            key: const Key('shooter-like-dismiss'),
            tooltip: s.shooterLikeDismiss,
            visualDensity: VisualDensity.compact,
            iconSize: 16,
            onPressed: onDismiss,
            icon: Icon(Icons.close, color: c.textTertiary),
          ),
        ],
      ),
    );
  }
}

/// Check list of everything that looks like each player. All items start
/// checked; the user unchecks wrong guesses and assigns the rest at once.
class ShooterLikenessPanel extends StatefulWidget {
  const ShooterLikenessPanel({
    super.key,
    required this.likenesses,
    required this.editable,
    required this.onAssign,
    this.onPreview,
  });

  final List<ShooterLikeness> likenesses;
  final bool editable;
  final Future<void> Function(JsonMap person, List<String> candidateIds)
  onAssign;
  final ValueChanged<String>? onPreview;

  @override
  State<ShooterLikenessPanel> createState() => _ShooterLikenessPanelState();
}

class _ShooterLikenessPanelState extends State<ShooterLikenessPanel> {
  final _off = <String>{};

  List<String> _checked(ShooterLikeness like) => [
    for (final item in like.items)
      if (!_off.contains('${like.id}/${item.key}')) ...item.candidateIds,
  ];

  @override
  Widget build(BuildContext context) {
    final s = shooterStrings(context);
    final c = AppColors.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Text(
            s.shooterLikeUncheckHint,
            style: theme.textTheme.bodySmall,
          ),
        ),
        for (final like in widget.likenesses)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        s.shooterLikePersonTitle(
                          shooterName(context, like.person),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelLarge,
                      ),
                    ),
                    Builder(
                      builder: (context) {
                        final all = like.items.every(
                          (i) => !_off.contains('${like.id}/${i.key}'),
                        );
                        return TextButton(
                          key: Key('shooter-like-toggle-all-${like.id}'),
                          style: shooterActionStyle(
                            context,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onPressed: () => setState(() {
                            final keys = [
                              for (final i in like.items) '${like.id}/${i.key}',
                            ];
                            if (all) {
                              _off.addAll(keys);
                            } else {
                              _off.removeAll(keys);
                            }
                          }),
                          child: Text(
                            all ? s.shooterLikeClear : s.shooterLikeSelectAll,
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 4),
                    Builder(
                      builder: (context) {
                        final ids = _checked(like);
                        return FilledButton(
                          key: Key('shooter-like-assign-${like.id}'),
                          style: shooterActionStyle(
                            context,
                            filled: true,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                          onPressed: widget.editable && ids.isNotEmpty
                              ? () => widget.onAssign(like.person, ids)
                              : null,
                          child: Text(
                            s.shooterLikeAssign(
                              shooterName(context, like.person),
                              ids.length,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final item in like.items)
                      _LikeTile(
                        key: Key('shooter-like-tile-${like.id}-${item.key}'),
                        item: item,
                        checked: !_off.contains('${like.id}/${item.key}'),
                        title: item.isGroup
                            ? s.shooterLikeGroupTile(item.candidateIds.length)
                            : item.label,
                        onToggle: () => setState(() {
                          final key = '${like.id}/${item.key}';
                          if (!_off.remove(key)) _off.add(key);
                        }),
                        onPreview: widget.onPreview == null
                            ? null
                            : () => widget.onPreview!(item.previewId),
                      ),
                  ],
                ),
              ],
            ),
          ),
        Divider(height: 1, color: c.border),
      ],
    );
  }
}

class _LikeTile extends StatelessWidget {
  const _LikeTile({
    super.key,
    required this.item,
    required this.checked,
    required this.title,
    required this.onToggle,
    required this.onPreview,
  });

  final ShooterLikeItem item;
  final bool checked;
  final String title;
  final VoidCallback onToggle;
  final VoidCallback? onPreview;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final crop = item.crop;
    final placeholder = ColoredBox(
      color: c.surface3,
      child: Icon(Icons.person_outline, color: c.textSecondary, size: 22),
    );
    return SizedBox(
      width: 104,
      height: 116,
      child: Material(
        color: c.surface2,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: shooterActionRadius,
          side: BorderSide(
            color: checked ? c.orange : c.borderStrong,
            width: checked ? 2 : 1,
          ),
        ),
        child: InkWell(
          onTap: onToggle,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Opacity(
                opacity: checked ? 1 : .42,
                child: crop == null
                    ? placeholder
                    : Image.file(
                        File(crop),
                        cacheWidth: 220,
                        fit: BoxFit.cover,
                        alignment: Alignment.topCenter,
                        errorBuilder: (_, _, _) => placeholder,
                      ),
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
                      colors: [Colors.transparent, Colors.black87],
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(6, 14, 6, 5),
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        height: 1.15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 5,
                left: 5,
                child: Semantics(
                  checked: checked,
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: checked ? c.orange : Colors.black54,
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(
                        color: checked ? c.orange : Colors.white70,
                      ),
                    ),
                    child: checked
                        ? Icon(Icons.check, size: 14, color: c.onOrange)
                        : null,
                  ),
                ),
              ),
              if (onPreview != null)
                Positioned(
                  top: 2,
                  right: 2,
                  child: IconButton(
                    key: Key('shooter-like-watch-${item.previewId}'),
                    tooltip: shooterStrings(context).shooterWatch,
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints.tightFor(
                      width: 26,
                      height: 26,
                    ),
                    padding: EdgeInsets.zero,
                    iconSize: 15,
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black54,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: onPreview,
                    icon: const Icon(Icons.play_arrow_rounded),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Review page: one dismissible line under the current clip's shooter. It
/// appears only after the reviewer labeled this clip, and never takes focus.
class ShooterReviewLikeHint extends ConsumerStatefulWidget {
  const ShooterReviewLikeHint({super.key, required this.candidateId});

  final String candidateId;

  @override
  ConsumerState<ShooterReviewLikeHint> createState() =>
      _ShooterReviewLikeHintState();
}

class _ShooterReviewLikeHintState extends ConsumerState<ShooterReviewLikeHint> {
  String? _dismissed;

  @override
  Widget build(BuildContext context) {
    final model = ref.watch(shooterGroupingProvider);
    final assignment = model.assignments
        .where((a) => a['candidate_id'] == widget.candidateId)
        .firstOrNull;
    final sid = assignment?['shooter_id'];
    if (sid is! String || assignment?['source'] != 'manual') {
      return const SizedBox.shrink();
    }
    final person =
        model.groups.where((g) => g['id'] == sid).firstOrNull ??
        model.members.where((p) => p['id'] == sid).firstOrNull;
    if (person == null || person['anonymous'] == true) {
      return const SizedBox.shrink();
    }
    final candidates = ref.watch(projectProvider.select((p) => p.candidates));
    final likes = shooterLikenesses(
      model,
      candidates: candidates,
      onlyPersonId: sid,
    );
    final clips = likes.firstOrNull?.clips.toList() ?? const [];
    final signature = '$sid:${clips.map((i) => i.key).join(',')}';
    if (clips.length < 2 || signature == _dismissed) {
      return const SizedBox.shrink();
    }
    final s = shooterStrings(context);
    final c = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Builder(
        builder: (anchor) => Row(
          key: const Key('shooter-review-like-hint'),
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.auto_awesome, size: 13, color: c.orange),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                s.shooterLikeReviewHint(
                  clips.length,
                  shooterName(context, person),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: c.textSecondary,
                  fontSize: 12,
                ),
              ),
            ),
            TextButton(
              key: const Key('shooter-review-like-open'),
              style: TextButton.styleFrom(
                foregroundColor: c.orange,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                minimumSize: const Size(0, 26),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: model.manualEditable
                  ? () => _showShooterLikePopover(
                      context,
                      personId: sid,
                      anchorContext: anchor,
                    )
                  : null,
              child: Text(
                s.shooterLikeReviewAction,
                style: const TextStyle(fontSize: 12),
              ),
            ),
            IconButton(
              key: const Key('shooter-review-like-dismiss'),
              tooltip: s.shooterLikeDismiss,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
              visualDensity: VisualDensity.compact,
              onPressed: () => setState(() => _dismissed = signature),
              icon: Icon(Icons.close, size: 14, color: c.textTertiary),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _showShooterLikePopover(
  BuildContext context, {
  required String personId,
  required BuildContext anchorContext,
}) async {
  Rect? anchor;
  final box = anchorContext.findRenderObject();
  if (box is RenderBox && box.hasSize) {
    anchor = box.localToGlobal(Offset.zero) & box.size;
  }
  final screen = MediaQuery.sizeOf(context);
  const width = 430.0;
  final maxHeight = (screen.height * .6).clamp(240.0, 460.0);
  final left = (anchor?.left ?? 8).clamp(
    8.0,
    (screen.width - width - 8).clamp(8.0, double.infinity),
  );
  final below = anchor == null || anchor.bottom + 6 + maxHeight < screen.height;
  await showDialog<void>(
    context: context,
    barrierColor: Colors.transparent,
    builder: (ctx) => Stack(
      children: [
        Positioned(
          left: left,
          top: below ? (anchor?.bottom ?? 8) + 6 : null,
          bottom: below ? null : screen.height - anchor!.top + 6,
          child: Material(
            key: const Key('shooter-like-popover'),
            elevation: 0,
            color: AppColors.of(ctx).surface,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
              side: BorderSide(
                color: AppColors.of(ctx).orange.withValues(alpha: .6),
              ),
            ),
            child: SizedBox(
              width: width,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxHeight),
                child: _LikePopoverBody(personId: personId),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _LikePopoverBody extends ConsumerWidget {
  const _LikePopoverBody({required this.personId});

  final String personId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final model = ref.watch(shooterGroupingProvider);
    final candidates = ref.watch(projectProvider.select((p) => p.candidates));
    final likes = shooterLikenesses(
      model,
      candidates: candidates,
      onlyPersonId: personId,
    ).map((l) => ShooterLikeness(l.person, l.clips.toList())).toList();
    if (likes.isEmpty || likes.first.items.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) Navigator.of(context).maybePop();
      });
      return const SizedBox(height: 1);
    }
    return SingleChildScrollView(
      child: ShooterLikenessPanel(
        likenesses: likes,
        editable: model.manualEditable,
        onAssign: (person, ids) async {
          await model.edit({
            'op': 'assign',
            'candidate_ids': ids,
            'shooter_id': person['id'],
          }, allowWhileRunning: true);
          if (context.mounted && model.error == null) {
            Navigator.of(context).maybePop();
          }
        },
      ),
    );
  }
}

/// Name prompt for a new group that also offers the roster's regulars, so
/// a known player is one tap away and never duplicated by a typed name.
Future<({String? name, JsonMap? member})?> _nameOrRosterMember(
  BuildContext context,
  String title,
  String initial,
  List<JsonMap> members,
) => showDialog<({String? name, JsonMap? member})>(
  context: context,
  builder: (ctx) {
    final s = shooterStrings(ctx);
    return _ShooterNameEditor(
      initial: initial,
      onSubmit: (name) => Navigator.pop(ctx, (name: name, member: null)),
      builder: (field, submit) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 340,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              field,
              if (members.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  s.shooterCreateGroupRegulars,
                  style: Theme.of(ctx).textTheme.labelSmall,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final member in members.take(12))
                      OutlinedButton(
                        key: Key('shooter-create-pick-${member['id']}'),
                        style:
                            shooterActionStyle(
                              ctx,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                            ).copyWith(
                              minimumSize: const WidgetStatePropertyAll(
                                Size(0, 32),
                              ),
                              foregroundColor: WidgetStatePropertyAll(
                                AppColors.of(ctx).textPrimary,
                              ),
                              side: WidgetStatePropertyAll(
                                BorderSide(
                                  color: AppColors.of(ctx).borderStrong,
                                ),
                              ),
                            ),
                        onPressed: () =>
                            Navigator.pop(ctx, (name: null, member: member)),
                        child: Text(shooterName(ctx, member)),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.shooterCancel),
          ),
          FilledButton(onPressed: submit, child: Text(s.shooterDone)),
        ],
      ),
    );
  },
);

/// Enlarged shooter close-up. Hover the small magnifier, or click it to keep
/// the picture open. It floats beside the card so the check box and actions
/// stay reachable.
class _CropZoomBadge extends StatefulWidget {
  const _CropZoomBadge({super.key, required this.path});

  final String path;

  @override
  State<_CropZoomBadge> createState() => _CropZoomBadgeState();
}

class _CropZoomBadgeState extends State<_CropZoomBadge> {
  final _portal = OverlayPortalController();
  bool _hover = false;
  bool _pinned = false;
  Rect _target = Rect.zero;

  bool get _open => _hover || _pinned;

  void _sync() {
    if (_open) {
      final card = context
          .findAncestorStateOfType<_WorkspaceCardState>()
          ?.context
          .findRenderObject();
      final box = card is RenderBox && card.hasSize
          ? card
          : context.findRenderObject() as RenderBox;
      _target = box.localToGlobal(Offset.zero) & box.size;
      if (!_portal.isShowing) _portal.show();
    } else if (_portal.isShowing) {
      _portal.hide();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = shooterStrings(context);
    final c = AppColors.of(context);
    return OverlayPortal(
      controller: _portal,
      overlayChildBuilder: (overlay) {
        final screen = MediaQuery.sizeOf(overlay);
        const width = 210.0;
        final height = (screen.height - 32).clamp(200.0, 320.0);
        final roomRight = screen.width - _target.right - 12;
        final left = roomRight >= width
            ? _target.right + 8
            : (_target.left - width - 8).clamp(8.0, screen.width - width - 8);
        // Start below the neighbouring card's check box and action row.
        final top = (_target.top + 52).clamp(
          8.0,
          (screen.height - height - 8).clamp(8.0, double.infinity),
        );
        return Positioned(
          left: left,
          top: top,
          child: IgnorePointer(
            ignoring: !_pinned,
            child: GestureDetector(
              onTap: () => setState(() {
                _pinned = false;
                _sync();
              }),
              child: Material(
                key: const Key('shooter-crop-zoom'),
                elevation: 0,
                color: c.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: BorderSide(color: c.orange, width: 2),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: width - 12,
                      maxHeight: height - 12,
                    ),
                    child: Image.file(
                      File(widget.path),
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.high,
                      errorBuilder: (_, _, _) => const SizedBox(
                        width: 60,
                        height: 60,
                        child: Icon(Icons.image_not_supported_outlined),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
      child: MouseRegion(
        onEnter: (_) => setState(() {
          _hover = true;
          _sync();
        }),
        onExit: (_) => setState(() {
          _hover = false;
          _sync();
        }),
        child: Tooltip(
          message: _open ? '' : s.shooterZoomTooltip,
          child: GestureDetector(
            key: const Key('shooter-crop-zoom-badge'),
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() {
              _pinned = !_pinned;
              _sync();
            }),
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: _open ? c.orange : Colors.black54,
                borderRadius: BorderRadius.circular(5),
              ),
              child: Icon(
                Icons.zoom_in,
                size: 16,
                color: _open ? c.onOrange : Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
