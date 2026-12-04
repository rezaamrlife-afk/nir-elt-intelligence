import 'models.dart';

/// Hand-written demo conversations. They are labelled "Sample" in the UI and
/// are NOT AI generated.
List<Chat> seedChats() {
  final now = DateTime.now();
  return [
    Chat(
      id: 'sample-1',
      modeId: 'niron',
      title: 'Present perfect vs past simple',
      isSample: true,
      updated: now.subtract(const Duration(hours: 2)),
      messages: [
        Message(
          id: 's1a',
          kind: MsgKind.user,
          text: 'Explain present perfect vs past simple with examples.',
          meta: 'Focus: Grammar · Level: B1',
        ),
        Message(
          id: 's1b',
          kind: MsgKind.sample,
          text: 'Use the past simple for finished actions at a specific time:\n'
              '"I visited Istanbul in 2019."\n\n'
              'Use the present perfect when the time is not specified or still relevant now:\n'
              '"I have visited Istanbul three times."\n\n'
              'Quick test: if you can add a finished time (yesterday, in 2019, last week), choose the past simple.',
        ),
      ],
    ),
    Chat(
      id: 'sample-2',
      modeId: 'nirve',
      title: 'Feedback on a sentence',
      isSample: true,
      updated: now.subtract(const Duration(days: 1, hours: 1)),
      messages: [
        Message(
          id: 's2a',
          kind: MsgKind.user,
          text: 'Give me feedback: "Despite of the rain, we went to the park."',
          meta: 'Text type: Paragraph · Level: B1',
        ),
        Message(
          id: 's2b',
          kind: MsgKind.sample,
          text: 'Correction: "Despite the rain, we went to the park."\n'
              'or "In spite of the rain, we went to the park."\n\n'
              'Tip: "despite" is never followed by "of"; "in spite of" always is.',
        ),
      ],
    ),
    Chat(
      id: 'sample-3',
      modeId: 'sim',
      title: 'Hotel check-in role-play',
      isSample: true,
      updated: now.subtract(const Duration(days: 3)),
      messages: [
        Message(
          id: 's3a',
          kind: MsgKind.user,
          text: 'Let\'s practise a hotel check-in.',
          meta: 'Scenario: Hotel check-in · Level: A2',
        ),
        Message(
          id: 's3b',
          kind: MsgKind.sample,
          text: 'Receptionist: Good evening, and welcome to the Grand Bosphorus. Do you have a reservation?\n\n'
              'Your turn: reply with your name and how many nights you are staying.',
        ),
      ],
    ),
  ];
}
