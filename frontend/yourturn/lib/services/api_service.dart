import 'dart:io';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../models/user.dart';
import '../models/chat.dart';
import '../models/message.dart';
import 'token_service.dart';

class ApiService {
  static const String baseUrl = 'https://api.yourturnapp.com';

  // Получение заголовков с авторизацией
  static Future<Map<String, String>> _getHeaders() async {
    final token = await TokenService.getAccessToken();
    final headers = <String, String>{
      'Content-Type': 'application/json',
    };
    
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    
    return headers;
  }

  // Загрузка feed пользователей
  static Future<List<User>> getFeed({
    int? limit,
    int? offset,
  }) async {
    try {
      final headers = await _getHeaders();
      final queryParams = <String, String>{};
      
      if (limit != null) queryParams['limit'] = limit.toString();
      if (offset != null) queryParams['offset'] = offset.toString();
      
      final uri = Uri.parse('$baseUrl/users/feed');
      final url = queryParams.isEmpty 
          ? uri 
          : uri.replace(queryParameters: queryParams);

      final response = await http.get(url, headers: headers);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        
        // Обработка разных форматов ответа
        List<dynamic> usersData;
        if (body is List) {
          usersData = body;
        } else if (body is Map && body.containsKey('users')) {
          usersData = body['users'] as List;
        } else if (body is Map && body.containsKey('data')) {
          usersData = body['data'] as List;
        } else {
          usersData = [];
        }

        return usersData.map((json) => User.fromJson(json)).toList();
      } else if (response.statusCode == 401) {
        // Токен невалидный, нужно обновить или перелогиниться
        throw Exception('Unauthorized. Please login again.');
      } else {
        throw Exception('Failed to load feed: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Error loading feed: $e');
    }
  }

  // Получение пары пользователей для выбора (choice screen)
  static Future<List<User>> getChoicePair() async {
    try {
      final headers = await _getHeaders();
      final url = Uri.parse('$baseUrl/users/choice-pair');

      final response = await http.get(url, headers: headers);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        
        // Обработка разных форматов ответа
        List<dynamic> usersData;
        if (body is List) {
          usersData = body;
        } else if (body is Map && body.containsKey('users')) {
          usersData = body['users'] as List;
        } else if (body is Map && body.containsKey('data')) {
          usersData = body['data'] as List;
        } else if (body is Map && body.containsKey('pair')) {
          usersData = body['pair'] as List;
        } else {
          // Если нет специального эндпоинта, получаем два пользователя из feed
          final feedUsers = await getFeed(limit: 2);
          return feedUsers.take(2).toList();
        }

        return usersData.map((json) => User.fromJson(json)).toList();
      } else if (response.statusCode == 401) {
        throw Exception('Unauthorized. Please login again.');
      } else {
        // Если эндпоинт не существует (404), используем fallback - получаем два пользователя из feed
        final feedUsers = await getFeed(limit: 2);
        return feedUsers.take(2).toList();
      }
    } catch (e) {
      throw Exception('Error loading choice pair: $e');
    }
  }

  // Получение текущего пользователя (профиль)
  static Future<User> getCurrentUser() async {
    try {
      final headers = await _getHeaders();
      final url = Uri.parse('$baseUrl/users/me');

      final response = await http.get(url, headers: headers);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);

        // Обработка разных форматов ответа
        Map<String, dynamic> userData;
        if (body is Map) {
          final bodyMap = Map<dynamic, dynamic>.from(body);
          if (bodyMap.containsKey('user')) {
            userData = Map<String, dynamic>.from(bodyMap['user'] as Map);
          } else if (bodyMap.containsKey('data')) {
            userData = Map<String, dynamic>.from(bodyMap['data'] as Map);
          } else {
            userData = Map<String, dynamic>.from(bodyMap);
          }
        } else {
          throw Exception('Invalid response format');
        }

        return User.fromJson(userData);
      } else if (response.statusCode == 401) {
        throw Exception('Unauthorized. Please login again.');
      } else {
        throw Exception('Failed to load profile: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Error loading current user: $e');
    }
  }

  // Обновление профиля пользователя
  static Future<User> updateProfile(Map<String, dynamic> profileData) async {
    try {
      final headers = await _getHeaders();
      final url = Uri.parse('$baseUrl/users/me');

      final response = await http.put(
        url,
        headers: headers,
        body: jsonEncode(profileData),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final body = jsonDecode(response.body);

        // Обработка разных форматов ответа
        Map<String, dynamic> userData;
        if (body is Map) {
          final bodyMap = Map<dynamic, dynamic>.from(body);
          if (bodyMap.containsKey('user')) {
            userData = Map<String, dynamic>.from(bodyMap['user'] as Map);
          } else if (bodyMap.containsKey('data')) {
            userData = Map<String, dynamic>.from(bodyMap['data'] as Map);
          } else {
            userData = Map<String, dynamic>.from(bodyMap);
          }
        } else {
          throw Exception('Invalid response format');
        }

        return User.fromJson(userData);
      } else if (response.statusCode == 401) {
        throw Exception('Unauthorized. Please login again.');
      } else {
        final body = jsonDecode(response.body);
        final errorMessage = body['message'] ?? 'Failed to update profile';
        throw Exception(errorMessage);
      }
    } catch (e) {
      throw Exception('Error updating profile: $e');
    }
  }

  // Загрузка фото профиля
  static Future<String> uploadPhoto(dynamic imageFile) async {
    try {
      final headers = await _getHeaders();
      // Удаляем Content-Type для multipart/form-data
      headers.remove('Content-Type');
      
      final url = Uri.parse('$baseUrl/users/me/photo');
      
      // Создаем multipart request
      final request = http.MultipartRequest('POST', url);
      request.headers.addAll(headers);
      
      // Добавляем файл
      String filePath;
      if (imageFile is String) {
        // Если это путь к файлу
        filePath = imageFile;
      } else if (imageFile is File) {
        // Если это File объект
        filePath = imageFile.path;
      } else {
        throw Exception('Invalid image file type');
      }
      request.files.add(await http.MultipartFile.fromPath('photo', filePath));
      
      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);
      
      if (response.statusCode == 200 || response.statusCode == 201) {
        final body = jsonDecode(response.body);
        
        // Обработка разных форматов ответа
        String imageUrl;
        if (body is Map) {
          imageUrl = body['imageUrl'] ?? body['photoUrl'] ?? body['url'] ?? '';
        } else if (body is String) {
          imageUrl = body;
        } else {
          throw Exception('Invalid response format');
        }
        
        return imageUrl;
      } else if (response.statusCode == 401) {
        throw Exception('Unauthorized. Please login again.');
      } else {
        final body = jsonDecode(response.body);
        final errorMessage = body['message'] ?? 'Failed to upload photo';
        throw Exception(errorMessage);
      }
    } catch (e) {
      throw Exception('Error uploading photo: $e');
    }
  }

  // Отправка лайка
  static Future<Map<String, dynamic>> sendLike(String userId) async {
    try {
      final headers = await _getHeaders();
      final url = Uri.parse('$baseUrl/likes');

      final response = await http.post(
        url,
        headers: headers,
        body: jsonEncode({
          'userId': userId,
          'likedUserId': userId, // или другой формат, зависит от API
        }),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final body = jsonDecode(response.body);
        return body as Map<String, dynamic>;
      } else if (response.statusCode == 401) {
        throw Exception('Unauthorized. Please login again.');
      } else {
        final body = jsonDecode(response.body);
        final errorMessage = body['message'] ?? 'Failed to send like';
        throw Exception(errorMessage);
      }
    } catch (e) {
      throw Exception('Error sending like: $e');
    }
  }

  // --- Chats (Mocked for now) ---
  static Future<List<ChatSummary>> getChats() async {
    try {
      final headers = await _getHeaders();
      final url = Uri.parse('$baseUrl/chats');

      final response = await http.get(url, headers: headers);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);

        List<dynamic> chatsData;
        if (body is List) {
          chatsData = body;
        } else if (body is Map && body.containsKey('chats')) {
          chatsData = body['chats'] as List;
        } else if (body is Map && body.containsKey('data')) {
          chatsData = body['data'] as List;
        } else {
          throw Exception('Invalid response format');
        }

        return chatsData
            .map((e) => ChatSummary.fromJson(_normalizeChatSummary(e)))
            .toList();
      } else if (response.statusCode == 401) {
        throw Exception('Unauthorized. Please login again.');
      } else {
        final errorBody = response.body.isNotEmpty ? jsonDecode(response.body) : null;
        final errorMessage = errorBody is Map && errorBody['message'] != null
            ? errorBody['message'] as String
            : 'Failed to load chats';
        throw Exception(errorMessage);
      }
    } catch (e) {
      throw Exception('Error loading chats: $e');
    }
  }

  static Future<List<Message>> getMessages(String chatId) async {
    try {
      final headers = await _getHeaders();
      final url = Uri.parse('$baseUrl/chats/$chatId/messages');

      final response = await http.get(url, headers: headers);

      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        
        // Обработка разных форматов ответа
        List<dynamic> messagesData;
        if (body is List) {
          messagesData = body;
        } else if (body is Map && body.containsKey('messages')) {
          messagesData = body['messages'] as List;
        } else if (body is Map && body.containsKey('data')) {
          messagesData = body['data'] as List;
        } else {
          messagesData = [];
        }

        return messagesData.map((json) => Message.fromJson(json)).toList();
      } else if (response.statusCode == 401) {
        throw Exception('Unauthorized. Please login again.');
      } else {
        final body = jsonDecode(response.body);
        final errorMessage = body['message'] ?? 'Failed to load messages';
        throw Exception(errorMessage);
      }
    } catch (e) {
      throw Exception('Error loading messages: $e');
    }
  }

  static Future<Message> sendMessage(String chatId, String text, {String? replyToMessageId, String? replyToText}) async {
    try {
      final headers = await _getHeaders();
      final url = Uri.parse('$baseUrl/chats/$chatId/messages');

      final payload = <String, dynamic>{
        'text': text,
        if (replyToMessageId != null) 'replyToMessageId': replyToMessageId,
        if (replyToText != null) 'replyToText': replyToText,
      };

      final response = await http.post(
        url,
        headers: headers,
        body: jsonEncode(payload),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final body = jsonDecode(response.body);

        Map<String, dynamic> messageData;
        if (body is Map) {
          final mapBody = Map<dynamic, dynamic>.from(body);
          if (mapBody.containsKey('message')) {
            messageData = Map<String, dynamic>.from(mapBody['message'] as Map);
          } else if (mapBody.containsKey('data')) {
            messageData = Map<String, dynamic>.from(mapBody['data'] as Map);
          } else {
            messageData = Map<String, dynamic>.from(mapBody);
          }
        } else {
          throw Exception('Invalid response format');
        }

        return Message.fromJson(messageData);
      } else if (response.statusCode == 401) {
        throw Exception('Unauthorized. Please login again.');
      } else {
        final body = response.body.isNotEmpty ? jsonDecode(response.body) : null;
        final errorMessage = body is Map && body['message'] != null
            ? body['message'] as String
            : 'Failed to send message';
        throw Exception(errorMessage);
      }
    } catch (e) {
      throw Exception('Error sending message: $e');
    }
  }

  // Пометка сообщений в чате как прочитанных
  static Future<void> markChatAsRead(String chatId) async {
    try {
      final headers = await _getHeaders();
      final url = Uri.parse('$baseUrl/chats/$chatId/read');

      final response = await http.post(
        url,
        headers: headers,
      );

      if (response.statusCode == 200 || response.statusCode == 204) {
        return;
      } else if (response.statusCode == 401) {
        throw Exception('Unauthorized. Please login again.');
      } else {
        final body = jsonDecode(response.body);
        final errorMessage = body['message'] ?? 'Failed to mark chat as read';
        throw Exception(errorMessage);
      }
    } catch (e) {
      throw Exception('Error marking chat as read: $e');
    }
  }

  static Map<String, dynamic> _normalizeChatSummary(dynamic raw) {
    if (raw is! Map) {
      throw Exception('Invalid chat data');
    }

    final map = Map<dynamic, dynamic>.from(raw);
    final participantRaw = map['user'] ??
        map['participant'] ??
        map['partner'] ??
        map['interlocutor'] ??
        map['friend'] ??
        {};
    final participant = participantRaw is Map
        ? Map<dynamic, dynamic>.from(participantRaw)
        : <dynamic, dynamic>{};

    final lastMessageRaw = map['lastMessage'] ?? map['last_message'];
    final lastMessage = lastMessageRaw is Map
        ? Map<dynamic, dynamic>.from(lastMessageRaw)
        : <dynamic, dynamic>{};

    String? chatId =
        map['chatId'] ?? map['id'] ?? map['chat_id'] ?? map['uuid'];
    String? userId = map['userId'] ??
        map['user_id'] ??
        participant['id'] ??
        participant['userId'] ??
        participant['user_id'];

    String userName = (map['userName'] ??
            map['user_name'] ??
            participant['name'] ??
            '')
        .toString()
        .trim();
    final firstName = (participant['firstName'] ?? participant['first_name'])
        ?.toString()
        .trim();
    final lastName =
        (participant['lastName'] ?? participant['last_name'])?.toString().trim();

    if (userName.isEmpty) {
      final buffer = <String>[];
      if (firstName != null && firstName.isNotEmpty) buffer.add(firstName);
      if (lastName != null && lastName.isNotEmpty) buffer.add(lastName);
      userName = buffer.join(' ').trim();
    }
    if (userName.isEmpty) {
      userName = 'Unknown user';
    }

    final avatarUrl = (map['userAvatarUrl'] ??
            map['user_avatar_url'] ??
            participant['avatarUrl'] ??
            participant['avatar_url'] ??
            participant['avatar'] ??
            participant['imageUrl'] ??
            participant['photoUrl'])
        ?.toString();

    final lastMessageText = (map['lastMessageText'] ??
            map['last_message_text'] ??
            lastMessage['text'] ??
            '')
        .toString();

    final lastMessageAt = (map['lastMessageAt'] ??
            map['last_message_at'] ??
            lastMessage['createdAt'] ??
            lastMessage['created_at'] ??
            map['updatedAt'] ??
            map['updated_at'] ??
            map['createdAt'] ??
            map['created_at'] ??
            DateTime.now().toIso8601String())
        .toString();

    final unreadRaw =
        map['unreadCount'] ?? map['unread_count'] ?? map['unread'] ?? 0;
    final unreadCount = unreadRaw is num
        ? unreadRaw.toInt()
        : int.tryParse(unreadRaw.toString()) ?? 0;

    if (chatId == null || chatId.toString().isEmpty) {
      throw Exception('Chat id is missing');
    }

    if (userId == null || userId.toString().isEmpty) {
      userId = '';
    }

    return {
      'chatId': chatId.toString(),
      'userId': userId.toString(),
      'userName': userName,
      'userAvatarUrl': avatarUrl,
      'lastMessageText': lastMessageText,
      'lastMessageAt': lastMessageAt,
      'unreadCount': unreadCount,
    };
  }
}

