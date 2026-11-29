/// user = typed by the learner; sample = hand-written demo content;
/// prototype = placeholder produced while no AI is connected;
/// assistant = a REAL model reply (only used once an AiService is connected).
enum MsgKind { user, sample, prototype, assistant }

class Message {
  Message({
    required this.id,
    required this.kind,
    required this.text,
    this.meta = '',
    DateTime? time,
  }) : time = time ?? DateTime.now();

  final String id;
  final MsgKind kind;
  final String text;
  final String meta; // mode options chosen when the message was sent
  final DateTime time;

  Map<String, dynamic> toJson() => {
        'id': id,
        'k': kind.index,
        't': text,
        'm': meta,
        'ts': time.millisecondsSinceEpoch,
      };

  factory Message.fromJson(Map<String, dynamic> j) => Message(
        id: j['id'] as String,
        kind: MsgKind.values[j['k'] as int],
        text: j['t'] as String,
        meta: (j['m'] as String?) ?? '',
        time: DateTime.fromMillisecondsSinceEpoch(j['ts'] as int),
      );
}

class Chat {
  Chat({
    required this.id,
    required this.modeId,
    this.title = '',
    List<Message>? messages,
    DateTime? updated,
    this.isSample = false,
  })  : messages = messages ?? [],
        updated = updated ?? DateTime.now();

  final String id;
  String modeId;
  String title;
  final List<Message> messages;
  DateTime updated;
  final bool isSample;

  Map<String, dynamic> toJson() => {
        'id': id,
        'mode': modeId,
        'title': title,
        'sample': isSample,
        'ts': updated.millisecondsSinceEpoch,
        'msgs': messages.map((m) => m.toJson()).toList(),
      };

  factory Chat.fromJson(Map<String, dynamic> j) => Chat(
        id: j['id'] as String,
        modeId: j['mode'] as String,
        title: j['title'] as String,
        isSample: (j['sample'] as bool?) ?? false,
        updated: DateTime.fromMillisecondsSinceEpoch(j['ts'] as int),
        messages: (j['msgs'] as List)
            .map((e) => Message.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}
