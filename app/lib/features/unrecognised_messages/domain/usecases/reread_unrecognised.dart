import 'package:hisaab/features/unrecognised_messages/domain/unrecognised_message.dart';
import 'package:hisaab/features/unrecognised_messages/domain/unrecognised_repository.dart';

/// Reads the waiting SMS again, so messages a newer version understands are
/// booked and leave the list (FR-38-16).
class RereadUnrecognised {
  /// Creates the use case. The second argument stores a message and says
  /// whether it was understood.
  const RereadUnrecognised(this._queue, this._read, {this.isAdvert});

  /// Waiting adverts are dismissed (FR-38-17).
  final bool Function(UnrecognisedMessage m)? isAdvert;

  final UnrecognisedRepository _queue;
  final Future<bool> Function(UnrecognisedMessage m) _read;

  /// How many messages left the list.
  Future<int> call() async {
    var done = 0;
    for (final m in await _queue.watchFresh().first) {
      if (m.body.isEmpty) continue;
      try {
        if (isAdvert?.call(m) ?? false) {
          await _queue.dismiss(m.id);
          continue;
        }
        if (m.source != UnrecognisedSource.sms) continue;
        if (!await _read(m)) continue;
        await _queue.markAdded(m.id);
        done++;
      } on Object {
        // One bad message must not stop the rest; it stays in the list.
      }
    }
    return done;
  }
}
