import 'package:christmas_wonderland/models/participant.dart';
import 'package:christmas_wonderland/services/api_client.dart';
import 'package:christmas_wonderland/services/secure_storage_service.dart';

/// In-memory API returning payloads shaped like the real NestJS responses.
class FakeApiClient extends ApiClient {
  FakeApiClient() : super(storage: SecureStorageService());

  final _now = DateTime.now().toUtc();

  @override
  Future<Map<String, dynamic>> getVillage() async => {
        'event': {
          'eventName': 'Christmas Wonderland',
          'giftBudget': '₹500 - ₹1000',
          'instructionsText': '1. Draw your child.\n2. Keep it secret.',
          'isRevealed': false,
          'secondsToReveal': 13 * 86400 + 9 * 3600 + 18 * 60 + 42,
        },
        'user': {
          'name': 'Alice Frost',
          'points': 75,
          'rank': 2,
          'hasPicked': false,
          'onboardingCompleted': false,
          'nextBadge': {'name': 'Reindeer Wrangler', 'pointsThreshold': 150},
        },
        'workshopProgress': {'pickedCount': 42, 'totalCount': 133, 'percentage': 32},
        'games': {'adventOpenedToday': false, 'triviaRemaining': 6},
        'activity': [
          {'emoji': '🎁', 'text': 'An elf drew their Secret Santa child', 'at': _now.subtract(const Duration(minutes: 3)).toIso8601String()},
          {'emoji': '✉️', 'text': 'A secret letter flew through the North Pole', 'at': _now.subtract(const Duration(hours: 2)).toIso8601String()},
        ],
        'announcements': [
          {'title': 'Welcome to Christmas Wonderland!', 'body': 'Complete your quiz to earn points.'},
          {'title': 'Dream Gifts Cutoff', 'body': 'Update your wishlist before the 20th.'},
        ],
        'elfTips': {'village': 'Tap the big red button to draw your child!'},
      };

  @override
  Future<Map<String, dynamic>> getChildProfile() async => {
        'child': {'id': 2, 'name': 'Bob Holly', 'category': 'Consultant'},
        'wishlist': {
          'interests': 'board games, baking',
          'hobbies': 'trekking',
          'favoriteColors': 'forest green',
          'favoriteBrands': '',
          'doNotWant': 'scented candles',
          'items': [
            {'title': 'Kindle Paperwhite', 'link': 'https://example.com/kindle'},
          ],
        },
        'clues': [
          {'question': 'Go-to hot drink?', 'answer': 'Masala Chai'},
        ],
      };

  @override
  Future<String> getGiftStatus() async => 'Purchased';

  @override
  Future<Map<String, dynamic>> getMailThreads() async => {
        'hasChildThread': true,
        'hasSantaThread': false,
        'childThread': [
          {'id': 1, 'senderLabel': 'You', 'isMine': true, 'body': 'Merry Christmas! 🎄', 'reaction': '❤️', 'createdAt': _now.toIso8601String()},
          {'id': 2, 'senderLabel': 'Your Child', 'isMine': false, 'body': 'Thank you, Santa!', 'reaction': null, 'createdAt': _now.toIso8601String()},
        ],
        'santaThread': <Map<String, dynamic>>[],
      };

  @override
  Future<List<Map<String, dynamic>>> getMyTasks() async => [
        {
          'id': 7,
          'fromSanta': true,
          'title': 'Decorate the pantry',
          'description': 'Bring one ornament for the pantry tree.',
          'pointsReward': 25,
          'dueAt': '2026-12-19T18:29:00.000Z',
          'overdue': false,
          'done': false,
          'completedAt': null,
          'createdAt': '2026-12-12T05:00:00.000Z',
        },
        {
          'id': 6,
          'title': 'Wear red on Friday',
          'description': '',
          'pointsReward': 30,
          'dueAt': null,
          'overdue': false,
          'done': true,
          'completedAt': '2026-12-12T06:00:00.000Z',
          'createdAt': '2026-12-11T05:00:00.000Z',
        },
      ];

  @override
  Future<Map<String, dynamic>> getTasksForChild() async => {
        'tasks': [
          {
            'id': 9,
            'title': 'Sing a carol at lunch',
            'description': '',
            'dueAt': '2026-12-18T18:29:00.000Z',
            'done': false,
            'completedAt': null,
            'createdAt': '2026-12-12T05:00:00.000Z',
          },
          {
            'id': 8,
            'title': 'Wear a Santa hat',
            'description': '',
            'dueAt': null,
            'done': true,
            'completedAt': '2026-12-12T07:00:00.000Z',
            'createdAt': '2026-12-11T05:00:00.000Z',
          },
        ],
        'pointsPerTask': 10,
        'maxOpen': 5,
        'canAddMore': true,
      };

  @override
  Future<Map<String, dynamic>> adminGetActivities() async => {
        'missions': [
          {'id': 1, 'title': 'Compliment Blizzard', 'description': 'Give three compliments.', 'category': 'Kindness', 'pointsReward': 20, 'isActive': true},
          {'id': 2, 'title': 'Cocoa Break', 'description': 'Share a cocoa.', 'category': 'Social', 'pointsReward': 15, 'isActive': false},
        ],
        'announcements': [
          {'id': 1, 'title': 'Party on Friday', 'body': 'Cake at 4pm.', 'sortOrder': 0, 'isActive': true},
        ],
        'trivia': [
          {'id': 1, 'questionText': 'Which reindeer has a red nose?', 'options': ['Dasher', 'Rudolph'], 'correctOption': 'Rudolph', 'pointsReward': 15, 'isActive': true},
        ],
      };

  @override
  Future<List<Map<String, dynamic>>> adminGetTasks() async => [
        {
          'id': 6,
          'title': 'Wear red on Friday',
          'description': '',
          'pointsReward': 30,
          'dueAt': '2026-12-19T18:29:00.000Z',
          'audience': 'ALL',
          'createdAt': '2026-12-11T05:00:00.000Z',
          'assignees': 127,
          'completed': 41,
        },
      ];

  @override
  Future<Map<String, dynamic>> adminGetTask(int id) async => {
        'id': id,
        'title': 'Wear red on Friday',
        'description': 'Festive fit!',
        'pointsReward': 30,
        'dueAt': null,
        'audience': 'PEOPLE',
        'createdAt': '2026-12-11T05:00:00.000Z',
        'people': [
          {'id': 2, 'name': 'Bob Holly', 'category': 'Employee', 'done': true, 'completedAt': '2026-12-12T06:00:00.000Z'},
          {'id': 3, 'name': 'Cara Frost', 'category': 'Intern', 'done': false, 'completedAt': null},
        ],
      };

  @override
  Future<List<Map<String, dynamic>>> getTodayMissions() async => [
        {
          'id': 1,
          'assignedDate': '2026-12-11',
          'isToday': true,
          'status': 'Assigned',
          'title': 'Compliment Blizzard',
          'category': 'Kindness',
          'description': 'Give three genuine compliments today.',
          'pointsReward': 20,
        },
        {
          'id': 2,
          'assignedDate': '2026-12-10',
          'isToday': false,
          'status': 'Rewarded',
          'title': 'Cocoa Break',
          'category': 'Social',
          'description': 'Invite someone for chai.',
          'pointsReward': 25,
        },
      ];

  @override
  Future<Map<String, dynamic>> getHallOfFame() async => {
        'leaderboard': [
          {'rank': 1, 'name': 'Bob Holly', 'category': 'Consultant', 'points': 90, 'isMe': false},
          {'rank': 2, 'name': 'Alice Frost', 'category': 'Employee', 'points': 75, 'isMe': true},
          {'rank': 3, 'name': 'Cara Snow', 'category': 'Intern', 'points': 40, 'isMe': false},
          {'rank': 4, 'name': 'Dev Pine', 'category': 'Employee', 'points': 10, 'isMe': false},
        ],
        'me': {'rank': 2, 'points': 75, 'nextBadge': {'name': 'Reindeer Wrangler', 'pointsThreshold': 150}},
        'badges': [
          {'name': 'Twinkle Rookie', 'description': '25 pts', 'pointsThreshold': 25, 'emoji': '🌟', 'unlocked': true},
          {'name': 'Tinsel Trainee', 'description': '75 pts', 'pointsThreshold': 75, 'emoji': '🎄', 'unlocked': true},
          {'name': 'Reindeer Wrangler', 'description': '150 pts', 'pointsThreshold': 150, 'emoji': '🦌', 'unlocked': false},
        ],
      };

  @override
  Future<Map<String, dynamic>> getAdvent() async => {
        'isActive': true,
        'totalPoints': 15,
        'days': [
          for (var d = 1; d <= 24; d++)
            {
              'day': d,
              'state': d == 3 ? 'opened' : d < 11 ? 'missed' : d == 11 ? 'today' : 'locked',
              'points': d == 3 ? 15 : null,
            },
        ],
      };

  @override
  Future<List<Map<String, dynamic>>> getTrivia() async => [
        {
          'id': 1,
          'questionText': 'Which reindeer has the glowing red nose?',
          'options': ['Dasher', 'Rudolph', 'Comet', 'Blitzen'],
          'pointsReward': 10,
          'alreadyAnswered': false,
        },
      ];

  @override
  Future<Map<String, dynamic>> getGuessClues() async => {
        'hasSanta': true,
        'clues': ['Masala Chai', 'Gadgets Everywhere'],
        'attemptsUsed': 1,
        'maxAttempts': 3,
        'alreadyGuessedCorrectly': false,
        'candidates': [
          {'id': 1, 'name': 'Alice Frost'},
          {'id': 3, 'name': 'Cara Snow'},
        ],
      };

  @override
  Future<Map<String, dynamic>> getReveal() async => {'isRevealed': false, 'secondsToReveal': 86400 * 13};

  @override
  Future<Map<String, dynamic>> getMyWishlist() async => {
        'canEdit': true,
        'cutoffAt': '2026-12-20T18:30:00.000Z',
        'wishlist': {
          'interests': 'board games, baking',
          'hobbies': '',
          'favoriteColors': '',
          'favoriteBrands': '',
          'doNotWant': '',
          'items': <Map<String, dynamic>>[],
        },
      };

  @override
  Future<List<Map<String, dynamic>>> getOnboardingQuestions() async => [
        {
          'id': 1,
          'questionText': 'Go-to hot drink on a chilly morning?',
          'options': ['Filter Coffee', 'Masala Chai', 'Hot Chocolate'],
          'pointsReward': 15,
          'myAnswer': null,
        },
      ];

  @override
  Future<Map<String, dynamic>> adminGetStats() async => {
        'participantCount': 133,
        'pickedCount': 42,
        'unpickedCount': 91,
        'percentage': 32,
        'wishlistCount': 60,
        'mailCount': 210,
        'totalPoints': 5400,
        'isRevealed': false,
      };

  @override
  Future<List<Participant>> getAvailablePicks() async => const [
        Participant(id: 2, name: 'Bob', category: 'Employee'),
      ];
}
