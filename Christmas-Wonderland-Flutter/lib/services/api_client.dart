import 'package:dio/dio.dart';
import '../config/app_config.dart';
import '../models/participant.dart';
import 'secure_storage_service.dart';

class AuthForbiddenException implements Exception {
  final String message;
  AuthForbiddenException(this.message);
}

class PickConflictException implements Exception {
  final String message;
  PickConflictException(this.message);
}

class PickValidationException implements Exception {
  final String message;
  PickValidationException(this.message);
}

class NetworkException implements Exception {
  final String message;
  NetworkException(this.message);
}

class ApiClient {
  final Dio _dio;
  final SecureStorageService _storage;
  void Function()? onSessionExpired;

  ApiClient({
    required SecureStorageService storage,
    Dio? dio,
    this.onSessionExpired,
  })  : _storage = storage,
        _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: AppConfig.apiBaseUrl,
                connectTimeout: const Duration(seconds: 10),
                receiveTimeout: const Duration(seconds: 15),
                headers: {'Content-Type': 'application/json'},
              ),
            ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _storage.getToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          if (error.response?.statusCode == 401 &&
              !error.requestOptions.path.contains('/auth/')) {
            await _storage.clearSession();
            onSessionExpired?.call();
          }
          handler.next(error);
        },
      ),
    );
  }

  Future<({String accessToken, Participant user})> loginWithGoogle(
    String idToken,
  ) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/auth/google/mobile',
        data: {'idToken': idToken},
      );
      final data = response.data!;
      final token = data['accessToken'] as String;
      final user = Participant.fromJson(data['user'] as Map<String, dynamic>);
      return (accessToken: token, user: user);
    } on DioException catch (e) {
      if (e.response?.statusCode == 403) {
        throw AuthForbiddenException('Please sign in with your office email');
      }
      throw NetworkException(
        'Unable to sign in right now. Please check your connection.',
      );
    }
  }

  Future<Map<String, dynamic>> getVillage() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/village');
      return res.data ?? {};
    } on DioException {
      throw NetworkException('Failed to load Christmas Village.');
    }
  }

  Future<List<Map<String, dynamic>>> getOnboardingQuestions() async {
    try {
      final res = await _dio.get<List<dynamic>>('/onboarding/questions');
      return (res.data ?? []).cast<Map<String, dynamic>>();
    } on DioException {
      throw NetworkException('Failed to load onboarding questions.');
    }
  }

  Future<int> submitOnboardingAnswers(List<Map<String, dynamic>> answers) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/onboarding/answers',
        data: {'answers': answers},
      );
      return (res.data?['pointsAwarded'] as int?) ?? 0;
    } on DioException {
      throw NetworkException('Failed to submit answers.');
    }
  }

  Future<Map<String, dynamic>> getMyWishlist() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/wishlist/me');
      return res.data ?? {};
    } on DioException {
      throw NetworkException('Failed to load your Dream Gifts.');
    }
  }

  /// Returns the points awarded (25 the first time a wishlist is saved).
  Future<int> updateMyWishlist(Map<String, dynamic> payload) async {
    try {
      final res = await _dio.put<Map<String, dynamic>>('/wishlist/me', data: payload);
      return (res.data?['pointsAwarded'] as int?) ?? 0;
    } on DioException catch (e) {
      throw NetworkException(_message(e) ?? 'Failed to save Dream Gifts.');
    }
  }

  Future<Map<String, dynamic>> getChildProfile() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/wishlist/child');
      return res.data ?? {};
    } on DioException {
      throw NetworkException('Draw your Secret Santa child first!');
    }
  }

  Future<Map<String, dynamic>> getMailThreads() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/mail/threads');
      return res.data ?? {};
    } on DioException {
      throw NetworkException('Failed to load North Pole Mail.');
    }
  }

  Future<void> sendMail(String thread, String body) async {
    try {
      await _dio.post('/mail/send', data: {'thread': thread, 'body': body});
    } on DioException catch (e) {
      throw NetworkException(_message(e) ?? 'Failed to send mail.');
    }
  }

  Future<void> reactToMail(int messageId, String reaction) async {
    try {
      await _dio.post('/mail/$messageId/react', data: {'reaction': reaction});
    } on DioException {
      throw NetworkException('Failed to add reaction.');
    }
  }

  Future<List<Map<String, dynamic>>> getTodayMissions() async {
    try {
      final res = await _dio.get<List<dynamic>>('/missions/today');
      return (res.data ?? []).cast<Map<String, dynamic>>();
    } on DioException {
      throw NetworkException('Failed to load missions.');
    }
  }

  Future<int> completeMission(int id) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>('/missions/$id/complete');
      return (res.data?['pointsAwarded'] as int?) ?? 0;
    } on DioException {
      throw NetworkException('Failed to complete mission.');
    }
  }

  // ── Tasks assigned by admins ──────────────────────────────────────────
  Future<List<Map<String, dynamic>>> getMyTasks() async {
    try {
      final res = await _dio.get<List<dynamic>>('/tasks');
      return (res.data ?? []).cast<Map<String, dynamic>>();
    } on DioException {
      throw NetworkException('Failed to load tasks.');
    }
  }

  Future<int> completeTask(int id) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>('/tasks/$id/complete');
      return (res.data?['pointsAwarded'] as int?) ?? 0;
    } on DioException catch (e) {
      throw NetworkException(_message(e) ?? 'Failed to complete task.');
    }
  }

  // ── Secret Santa → child tasks ────────────────────────────────────────
  /// `{tasks: [...], pointsPerTask, maxOpen, canAddMore}`.
  Future<Map<String, dynamic>> getTasksForChild() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/tasks/for-child');
      return res.data ?? {};
    } on DioException catch (e) {
      throw NetworkException(_message(e) ?? 'Failed to load tasks.');
    }
  }

  Future<void> createTaskForChild({required String title, String description = '', DateTime? dueAt}) async {
    try {
      await _dio.post<void>('/tasks/for-child', data: {
        'title': title,
        if (description.isNotEmpty) 'description': description,
        if (dueAt != null) 'dueAt': dueAt.toUtc().toIso8601String(),
      });
    } on DioException catch (e) {
      throw NetworkException(_message(e) ?? 'Couldn\'t set the task.');
    }
  }

  Future<void> withdrawTaskForChild(int id) async {
    try {
      await _dio.delete<void>('/tasks/for-child/$id');
    } on DioException catch (e) {
      throw NetworkException(_message(e) ?? 'Couldn\'t remove the task.');
    }
  }

  // ── Admin: activities (missions, announcements, trivia) ───────────────
  /// `{missions: [...], announcements: [...], trivia: [...]}`, including switched-off ones.
  Future<Map<String, dynamic>> adminGetActivities() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/admin/activities');
      return res.data ?? {};
    } on DioException {
      throw NetworkException('Failed to load activities.');
    }
  }

  /// [kind] is `missions`, `announcements` or `trivia`; omit [id] to add a new one.
  Future<void> adminSaveActivity(String kind, Map<String, dynamic> data, {int? id}) async {
    try {
      if (id == null) {
        await _dio.post<void>('/admin/activities/$kind', data: data);
      } else {
        await _dio.put<void>('/admin/activities/$kind/$id', data: data);
      }
    } on DioException catch (e) {
      throw NetworkException(_message(e) ?? 'Couldn\'t save it.');
    }
  }

  Future<void> adminSetActivityActive(String kind, int id, bool isActive) async {
    try {
      await _dio.patch<void>('/admin/activities/$kind/$id/active', data: {'isActive': isActive});
    } on DioException {
      throw NetworkException('Couldn\'t update it.');
    }
  }

  Future<List<Map<String, dynamic>>> adminGetTasks() async {
    try {
      final res = await _dio.get<List<dynamic>>('/admin/tasks');
      return (res.data ?? []).cast<Map<String, dynamic>>();
    } on DioException {
      throw NetworkException('Failed to load tasks.');
    }
  }

  Future<Map<String, dynamic>> adminGetTask(int id) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/admin/tasks/$id');
      return res.data ?? {};
    } on DioException {
      throw NetworkException('Failed to load the task.');
    }
  }

  /// Returns `{id, assignees, emailed}`.
  Future<Map<String, dynamic>> adminCreateTask({
    required String title,
    required String description,
    required int pointsReward,
    DateTime? dueAt,
    required String audience,
    List<int>? participantIds,
    bool notify = true,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/admin/tasks',
        data: {
          'title': title,
          'description': description,
          'pointsReward': pointsReward,
          if (dueAt != null) 'dueAt': dueAt.toUtc().toIso8601String(),
          'audience': audience,
          if (participantIds != null) 'participantIds': participantIds,
          'notify': notify,
        },
      );
      return res.data ?? {};
    } on DioException catch (e) {
      throw NetworkException(_message(e) ?? 'Couldn\'t create the task.');
    }
  }

  Future<void> adminWithdrawTask(int id) async {
    try {
      await _dio.delete<void>('/admin/tasks/$id');
    } on DioException {
      throw NetworkException('Couldn\'t withdraw the task.');
    }
  }

  /// Everyone, for picking specific people: `[{id, name, category, hasEmail}]`.
  Future<List<Map<String, dynamic>>> adminGetParticipants() async {
    try {
      final res = await _dio.get<List<dynamic>>('/admin/participants');
      return (res.data ?? []).cast<Map<String, dynamic>>();
    } on DioException {
      throw NetworkException('Failed to load participants.');
    }
  }

  Future<Map<String, dynamic>> getHallOfFame() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/hall-of-fame');
      return res.data ?? {};
    } on DioException {
      throw NetworkException('Failed to load Hall of Fame.');
    }
  }

  Future<List<Map<String, dynamic>>> getTrivia() async {
    try {
      final res = await _dio.get<List<dynamic>>('/games/trivia');
      return (res.data ?? []).cast<Map<String, dynamic>>();
    } on DioException {
      throw NetworkException('Failed to load trivia.');
    }
  }

  Future<Map<String, dynamic>> answerTrivia(int questionId, String option) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/games/trivia/answer',
        data: {'questionId': questionId, 'selectedOption': option},
      );
      return res.data ?? {};
    } on DioException {
      throw NetworkException('Failed to submit answer.');
    }
  }

  Future<Map<String, dynamic>> getReveal() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/reveal');
      return res.data ?? {};
    } on DioException {
      throw NetworkException('Failed to load Grand Reveal.');
    }
  }

  // ── Advent calendar ────────────────────────────────────────────────
  Future<Map<String, dynamic>> getAdvent() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/games/advent');
      return res.data ?? {};
    } on DioException {
      throw NetworkException('Failed to load the Advent Calendar.');
    }
  }

  Future<Map<String, dynamic>> openAdventDoor() async {
    try {
      final res = await _dio.post<Map<String, dynamic>>('/games/advent/open');
      return res.data ?? {};
    } on DioException catch (e) {
      throw NetworkException(_message(e) ?? 'That door is stuck! Try again.');
    }
  }

  // ── Guess my Santa ─────────────────────────────────────────────────
  Future<Map<String, dynamic>> getGuessClues() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/guess/clues');
      return res.data ?? {};
    } on DioException {
      throw NetworkException('Failed to load your Santa clues.');
    }
  }

  Future<Map<String, dynamic>> submitGuess(int participantId) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/guess',
        data: {'guessedParticipantId': participantId},
      );
      return res.data ?? {};
    } on DioException catch (e) {
      throw NetworkException(_message(e) ?? 'Failed to submit your guess.');
    }
  }

  // ── Gift tracker ───────────────────────────────────────────────────
  Future<String> getGiftStatus() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/gift-tracker');
      return (res.data?['status'] as String?) ?? 'Not Started';
    } on DioException {
      throw NetworkException('Failed to load gift progress.');
    }
  }

  Future<String> updateGiftStatus(String status) async {
    try {
      final res = await _dio.put<Map<String, dynamic>>(
        '/gift-tracker',
        data: {'status': status},
      );
      return (res.data?['status'] as String?) ?? status;
    } on DioException {
      throw NetworkException('Failed to update gift progress.');
    }
  }

  // ── Admin ──────────────────────────────────────────────────────────
  Future<Map<String, dynamic>> adminGetStats() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/admin/stats');
      return res.data ?? {};
    } on DioException {
      throw NetworkException('Failed to load event stats.');
    }
  }

  Future<bool> adminSetRevealed(bool revealed) async {
    try {
      final res = await _dio.put<Map<String, dynamic>>(
        '/admin/reveal',
        data: {'isRevealed': revealed},
      );
      return res.data?['isRevealed'] == true;
    } on DioException {
      throw NetworkException('Failed to update the Grand Reveal.');
    }
  }

  String? _message(DioException e) {
    final data = e.response?.data;
    if (data is Map && data['message'] != null) {
      final m = data['message'];
      return m is List ? m.join(', ') : m.toString();
    }
    return null;
  }

  /// Emails everyone who hasn't drawn yet. Returns `{recipients, emailEnabled}`.
  Future<Map<String, dynamic>> adminSendDrawReminder() async {
    try {
      final res = await _dio.post<Map<String, dynamic>>('/admin/notify/draw-reminder');
      return res.data ?? {};
    } on DioException catch (e) {
      throw NetworkException(_message(e) ?? 'Couldn\'t send the reminder.');
    }
  }

  /// Emails every participant. Returns `{recipients, emailEnabled}`.
  Future<Map<String, dynamic>> adminBroadcast(String subject, String message) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/admin/notify/broadcast',
        data: {'subject': subject, 'message': message},
      );
      return res.data ?? {};
    } on DioException catch (e) {
      throw NetworkException(_message(e) ?? 'Couldn\'t send the announcement.');
    }
  }

  Future<int> adminAutoComplete() async {
    try {
      final res = await _dio.post<Map<String, dynamic>>('/admin/auto-complete');
      return (res.data?['assignedCount'] as int?) ?? 0;
    } on DioException {
      throw NetworkException('Auto-complete failed.');
    }
  }

  Future<List<Map<String, dynamic>>> adminGetMapping() async {
    try {
      final res = await _dio.get<List<dynamic>>('/admin/mapping');
      return (res.data ?? []).cast<Map<String, dynamic>>();
    } on DioException {
      throw NetworkException('Failed to load mapping.');
    }
  }

  Future<List<Participant>> getAvailablePicks() async {
    try {
      final response = await _dio.get<List<dynamic>>('/picks/available');
      final list = response.data ?? [];
      return list
          .map((e) => Participant.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException {
      throw NetworkException('Failed to load available participants.');
    }
  }

  Future<Participant?> getMyPick() async {
    try {
      final response = await _dio.get<dynamic>('/picks/me');
      if (response.data == null || response.data == '') return null;
      return Participant.fromJson(response.data as Map<String, dynamic>);
    } on DioException {
      throw NetworkException('Failed to load your Secret Santa pick.');
    }
  }

  Future<Participant> createPick(int receiverId) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/picks',
        data: {'receiverId': receiverId},
      );
      return Participant.fromJson(response.data!);
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      final msg = (e.response?.data is Map<String, dynamic>)
          ? (e.response!.data['message']?.toString() ?? '')
          : '';
      if (status == 409) {
        throw PickConflictException(
          msg.isNotEmpty ? msg : 'This person was already taken!',
        );
      }
      if (status == 400) {
        throw PickValidationException(
          msg.isNotEmpty ? msg : 'Please choose a different card',
        );
      }
      throw NetworkException('Could not confirm your pick. Please try again.');
    }
  }
}
