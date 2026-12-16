import 'package:bhe_core/bhe_core.dart';

enum ReviewChange { selection, player, note, range, nonShot, shotPoints }

/// Only fields belonging to this review operation are retained.
class ReviewFields {
  const ReviewFields({
    this.selection,
    this.reviewed,
    this.players = const [],
    this.note,
    this.startMs,
    this.endMs,
    this.rangeEdited,
    this.nonShotAt,
    this.priorSelection,
    this.shotPoints,
  });
  final CandidateSelection? selection;
  final bool? reviewed;
  final List<String> players;
  final String? note;
  final int? startMs;
  final int? endMs;
  final bool? rangeEdited;
  final DateTime? nonShotAt;
  final CandidateSelection? priorSelection;
  final int? shotPoints;

  factory ReviewFields.capture(ReviewChange kind, Candidate c) =>
      switch (kind) {
        ReviewChange.selection => ReviewFields(
          selection: c.selection,
          reviewed: c.reviewed,
          nonShotAt: c.nonShotAt,
          priorSelection: c.priorSelection,
        ),
        ReviewChange.player => ReviewFields(players: c.effectivePlayers),
        ReviewChange.note => ReviewFields(note: c.note),
        ReviewChange.range => ReviewFields(
          startMs: c.startMs,
          endMs: c.endMs,
          rangeEdited: c.rangeEdited,
        ),
        ReviewChange.nonShot => ReviewFields(
          selection: c.selection,
          nonShotAt: c.nonShotAt,
          priorSelection: c.priorSelection,
        ),
        ReviewChange.shotPoints => ReviewFields(shotPoints: c.shotPoints),
      };

  Candidate apply(Candidate current, ReviewChange kind) => switch (kind) {
    ReviewChange.selection => current.copyWith(
      selection: selection,
      reviewed: reviewed,
      nonShotAt: nonShotAt,
      clearNonShotAt: nonShotAt == null,
      priorSelection: priorSelection,
      clearPriorSelection: priorSelection == null,
    ),
    ReviewChange.player => current.copyWith(players: players),
    ReviewChange.note => current.copyWith(note: note, clearNote: note == null),
    ReviewChange.range => current.copyWith(
      startMs: startMs,
      endMs: endMs,
      rangeEdited: rangeEdited,
    ),
    ReviewChange.nonShot => current.copyWith(
      selection: selection,
      nonShotAt: nonShotAt,
      clearNonShotAt: nonShotAt == null,
      priorSelection: priorSelection,
      clearPriorSelection: priorSelection == null,
    ),
    ReviewChange.shotPoints => current.copyWith(
      shotPoints: shotPoints,
      clearShotPoints: shotPoints == null,
    ),
  };
}

class ReviewEntry {
  ReviewEntry(this.kind, this.before, this.focusId, {this.foldedView});
  final ReviewChange kind;
  final Map<String, ReviewFields> before;
  final String focusId;
  final bool? foldedView;
  int sequence = -1;
}

class ReviewHistory {
  final List<ReviewEntry> _entries = [];
  final List<ReviewEntry> _pending = [];
  int _sequence = 0;
  Iterable<ReviewEntry> get allEntries => [..._entries, ..._pending];
  bool get canUndo => _entries.isNotEmpty;
  void clear() {
    _entries.clear();
    _pending.clear();
  }

  void add(ReviewEntry entry) {
    if (entry.before.isEmpty) return;
    if (entry.sequence < 0) entry.sequence = _sequence++;
    _entries.add(entry);
    _entries.sort((a, b) => a.sequence.compareTo(b.sequence));
    if (_entries.length > 20) _entries.removeAt(0);
  }

  void remapPlayer(String oldName, String? newName) {
    for (final entry in allEntries) {
      if (entry.kind != ReviewChange.player) continue;
      for (final item in entry.before.entries.toList()) {
        if (item.value.players.contains(oldName)) {
          entry.before[item.key] = ReviewFields(
            players: [
              for (final name in item.value.players)
                if (name == oldName) ...[?newName] else name,
            ],
          );
        }
      }
    }
  }

  ReviewEntry? pop() {
    if (_entries.isEmpty) return null;
    final entry = _entries.removeLast();
    _pending.add(entry);
    return entry;
  }

  bool complete(ReviewEntry entry) => _pending.remove(entry);
  bool restore(ReviewEntry entry) {
    if (!_pending.remove(entry)) return false;
    add(entry);
    return true;
  }
}

Candidate restoreReviewFields(
  Candidate current,
  ReviewFields fields,
  ReviewChange kind,
) => fields.apply(current, kind);
