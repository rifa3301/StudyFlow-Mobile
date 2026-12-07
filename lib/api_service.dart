import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

class ApiService {
  static const String baseUrl = 'http://10.15.39.57:5000';

  // Fetch backend message
  static Future<String> getMessage() async {
    final url = Uri.parse('$baseUrl/');
    final response = await http.get(url);

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return data['message'];
    } else {
      throw Exception('Failed to connect to backend');
    }
  }

  // Create a task for the authenticated user (REST)
  static Future<Map<String, dynamic>> createTask({
    required String token,
    required String title,
    required String description,
    required String subject,
    required String priority,
    required String dueDate,
  }) async {
    final url = Uri.parse('$baseUrl/api/tasks');

    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'title': title,
        'description': description,
        'subject': subject,
        'priority': priority,
        'dueDate': dueDate,
      }),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 201) {
      return Map<String, dynamic>.from(data);
    } else {
      throw Exception(data['message'] ?? 'Failed to create task');
    }
  }

  // Update task status (REST PATCH)
  static Future<Map<String, dynamic>> updateTaskStatus({
    required String token,
    required int taskId,
    required String status,
  }) async {
    if (!['pending', 'completed'].contains(status)) {
      throw Exception('Invalid task status');
    }

    final url = Uri.parse('$baseUrl/api/tasks/$taskId');

    final response = await http.patch(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'status': status,
      }),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return Map<String, dynamic>.from(data);
    } else {
      throw Exception(
        data['message'] ?? 'Failed to update task status',
      );
    }
  }

  // Delete a task (REST DELETE)
  static Future<Map<String, dynamic>> deleteTask({
    required String token,
    required int taskId,
  }) async {
    final url = Uri.parse('$baseUrl/api/tasks/$taskId');

    final response = await http.delete(
      url,
      headers: {
        'Authorization': 'Bearer $token',
      },
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return Map<String, dynamic>.from(data);
    } else {
      throw Exception(
        data['message'] ?? 'Failed to delete task',
      );
    }
  }

  // Get paginated tasks for the authenticated user (REST)
  // Retained for other screens that still use REST.
  static Future<Map<String, dynamic>> getTasks({
    required String token,
    required int page,
    int limit = 2,
  }) async {
    final url = Uri.parse(
      '$baseUrl/api/tasks?page=$page&limit=$limit',
    );

    final response = await http.get(
      url,
      headers: {
        'Authorization': 'Bearer $token',
      },
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      final List<dynamic> tasks = data['tasks'];

      return {
        'tasks': tasks
            .map((task) => Map<String, dynamic>.from(task))
            .toList(),
        'pagination': Map<String, dynamic>.from(data['pagination']),
      };
    } else {
      throw Exception(
        data['message'] ?? 'Failed to retrieve tasks',
      );
    }
  }

  // Get paginated tasks using GraphQL (Planner)
  static Future<Map<String, dynamic>> getTasksGraphQL({
    required String token,
    required int page,
    int limit = 2,
  }) async {
    const query = r'''
      query GetTasks($page: Int!, $limit: Int!) {
        tasks(page: $page, limit: $limit) {
          currentPage
          totalPages
          totalTasks
          limit
          tasks {
            taskId
            title
            description
            subject
            priority
            status
            dueDate
            createdAt
          }
        }
      }
    ''';

    final response = await http.post(
      Uri.parse('$baseUrl/graphql'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'query': query,
        'variables': {
          'page': page,
          'limit': limit,
        },
      }),
    );

    if (response.statusCode != 200) {
      throw Exception(
        'GraphQL request failed: ${response.statusCode}',
      );
    }

    final responseData = jsonDecode(response.body);

    if (responseData['errors'] != null) {
      throw Exception(
        responseData['errors'][0]['message'] ??
            'Unable to load tasks.',
      );
    }

    final result = responseData['data']?['tasks'];

    if (result == null) {
      throw Exception(
        'No task data was returned by GraphQL.',
      );
    }

    final List<dynamic> graphQLTasks = result['tasks'] ?? [];

    final tasks = graphQLTasks.map((task) {
      return {
        'task_id': task['taskId'],
        'title': task['title'],
        'description': task['description'],
        'subject': task['subject'],
        'priority': task['priority'],
        'status': task['status'],
        'due_date': task['dueDate'],
        'created_at': task['createdAt'],
      };
    }).toList();

    return {
      'tasks': tasks,
      'pagination': {
        'currentPage': result['currentPage'],
        'totalPages': result['totalPages'],
        'totalTasks': result['totalTasks'],
        'limit': result['limit'],
      },
    };
  }

  // Check username availability
  static Future<bool> checkUsername(String username) async {
    final url = Uri.parse(
      '$baseUrl/api/auth/check-username?username=${Uri.encodeQueryComponent(username)}',
    );

    final response = await http.get(url);
    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return data['available'] as bool;
    } else {
      throw Exception(data['message'] ?? 'Username check failed');
    }
  }

  // Register a user
  static Future<Map<String, dynamic>> register({
    required String username,
    required String fullName,
    required String email,
    required String phone,
    required String password,
  }) async {
    final url = Uri.parse('$baseUrl/api/auth/register');

    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'username': username,
        'fullName': fullName,
        'email': email,
        'phone': phone,
        'password': password,
      }),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 201) {
      return Map<String, dynamic>.from(data);
    } else {
      throw Exception(data['message'] ?? 'Registration failed');
    }
  }

  // Login
  static Future<Map<String, dynamic>> login({
    required String identifier,
    required String password,
  }) async {
    final url = Uri.parse('$baseUrl/api/auth/login');

    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'identifier': identifier,
        'password': password,
      }),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return Map<String, dynamic>.from(data);
    } else {
      throw Exception(data['message'] ?? 'Login failed');
    }
  }

  // Verify login email OTP
  static Future<Map<String, dynamic>> verifyLoginOtp({
    required String challengeId,
    required String otp,
  }) async {
    final url = Uri.parse('$baseUrl/api/auth/verify-login-otp');

    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'challengeId': challengeId,
        'otp': otp,
      }),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return Map<String, dynamic>.from(data);
    } else {
      throw Exception(
        data['message'] ?? 'Login OTP verification failed',
      );
    }
  }

  // Refresh an authenticated session
  static Future<Map<String, dynamic>> refreshSession({
    required String refreshToken,
  }) async {
    final url = Uri.parse('$baseUrl/api/auth/refresh');

    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'refreshToken': refreshToken,
      }),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return Map<String, dynamic>.from(data);
    } else {
      throw Exception(
        data['message'] ?? 'Session refresh failed',
      );
    }
  }

  // Logout and revoke the current session
  static Future<Map<String, dynamic>> logout({
    required String token,
  }) async {
    final url = Uri.parse('$baseUrl/api/auth/logout');

    final response = await http.post(
      url,
      headers: {
        'Authorization': 'Bearer $token',
      },
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return Map<String, dynamic>.from(data);
    } else {
      throw Exception(
        data['message'] ?? 'Logout failed',
      );
    }
  }

  // Get authenticated user
  static Future<Map<String, dynamic>> getCurrentUser(
      String token,
      ) async {
    final url = Uri.parse('$baseUrl/api/auth/me');

    final response = await http.get(
      url,
      headers: {
        'Authorization': 'Bearer $token',
      },
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return Map<String, dynamic>.from(data['user']);
    } else {
      throw Exception(
        data['message'] ?? 'Failed to retrieve user',
      );
    }
  }

  // Request an email or phone OTP
  static Future<Map<String, dynamic>> sendOtp({
    required String token,
    required String channel,
  }) async {
    final url = Uri.parse('$baseUrl/api/auth/send-otp');

    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'channel': channel,
      }),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return Map<String, dynamic>.from(data);
    } else {
      throw Exception(data['message'] ?? 'Failed to send OTP');
    }
  }

  // Verify an email or phone OTP
  static Future<Map<String, dynamic>> verifyOtp({
    required String token,
    required String channel,
    required String otp,
  }) async {
    final url = Uri.parse('$baseUrl/api/auth/verify-otp');

    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'channel': channel,
        'otp': otp,
      }),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return Map<String, dynamic>.from(data);
    } else {
      throw Exception(
        data['message'] ?? 'OTP verification failed',
      );
    }
  }

  // Complete registration after both email and phone have been verified.
  static Future<Map<String, dynamic>> completeRegistration({
    required String registrationToken,
  }) async {
    final url = Uri.parse('$baseUrl/api/auth/complete-registration');

    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $registrationToken',
      },
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return Map<String, dynamic>.from(data);
    }

    throw Exception(
      data['message'] ?? 'Could not complete registration',
    );
  }

  // Create a study resource using an external URL
  static Future<Map<String, dynamic>> createResource({
    required String token,
    required String title,
    required String description,
    required String category,
    required String resourceType,
    required String resourceUrl,
    required String visibility,
  }) async {
    final url = Uri.parse('$baseUrl/api/resources');

    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'title': title,
        'description': description,
        'category': category,
        'resourceType': resourceType,
        'resourceUrl': resourceUrl,
        'visibility': visibility,
      }),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 201) {
      return Map<String, dynamic>.from(data);
    } else {
      throw Exception(
        data['message'] ?? 'Failed to create resource',
      );
    }
  }

  // Upload an image or PDF to Cloudinary and create a study resource
  static Future<Map<String, dynamic>> uploadResourceFile({
    required String token,
    required PlatformFile file,
    required String title,
    required String description,
    required String category,
    required String visibility,
  }) async {
    // Read the selected file using file_picker 13.x API.
    final bytes = await file.readAsBytes();

    if (bytes.isEmpty) {
      throw Exception('The selected file is empty.');
    }

    // Determine MIME type from the file extension.
    final extension = file.extension?.toLowerCase();

    final mimeType = switch (extension) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      'pdf' => 'application/pdf',
      _ => throw Exception(
        'Unsupported file type. Select JPG, PNG, WEBP, GIF or PDF.',
      ),
    };

    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/api/resources/upload'),
    );

    request.headers['Authorization'] = 'Bearer $token';

    request.fields['title'] = title;
    request.fields['description'] = description;
    request.fields['category'] = category;
    request.fields['visibility'] = visibility;

    request.files.add(
      http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: file.name,
        contentType: MediaType.parse(mimeType),
      ),
    );

    final streamedResponse = await request.send();

    final response = await http.Response.fromStream(
      streamedResponse,
    );

    final dynamic decodedData = jsonDecode(response.body);

    if (response.statusCode == 201) {
      return Map<String, dynamic>.from(decodedData);
    }

    final errorMessage = decodedData is Map
        ? decodedData['message']?.toString()
        : null;

    throw Exception(
      errorMessage ?? 'Failed to upload resource file.',
    );
  }

  // Retrieve resources available to the authenticated user
  static Future<List<Map<String, dynamic>>> getResources({
    required String token,
  }) async {
    final url = Uri.parse('$baseUrl/api/resources');

    final response = await http.get(
      url,
      headers: {
        'Authorization': 'Bearer $token',
      },
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      final List<dynamic> resources = data['resources'];

      return resources
          .map((resource) => Map<String, dynamic>.from(resource))
          .toList();
    } else {
      throw Exception(
        data['message'] ?? 'Failed to retrieve resources',
      );
    }
  }

  // Submit or update a rating for a resource
  static Future<Map<String, dynamic>> rateResource({
    required String token,
    required int resourceId,
    required int rating,
  }) async {
    if (rating < 1 || rating > 5) {
      throw Exception('Rating must be between 1 and 5');
    }

    final url = Uri.parse(
      '$baseUrl/api/resources/$resourceId/rating',
    );

    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'rating': rating,
      }),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200 || response.statusCode == 201) {
      return Map<String, dynamic>.from(data);
    } else {
      throw Exception(
        data['message'] ?? 'Failed to submit rating',
      );
    }
  }

  // Retrieve study places for the authenticated user
  static Future<List<Map<String, dynamic>>> getStudyPlaces({
    required String token,
  }) async {
    final url = Uri.parse('$baseUrl/api/study-places');

    final response = await http.get(
      url,
      headers: {
        'Authorization': 'Bearer $token',
      },
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      final List<dynamic> places = data['studyPlaces'];

      return places
          .map((place) => Map<String, dynamic>.from(place))
          .toList();
    } else {
      throw Exception(
        data['message'] ?? 'Failed to retrieve study places',
      );
    }
  }

  // Retrieve comments for a resource
  static Future<List<Map<String, dynamic>>> getResourceComments({
    required String token,
    required int resourceId,
  }) async {
    final url = Uri.parse(
      '$baseUrl/api/resources/$resourceId/comments',
    );

    final response = await http.get(
      url,
      headers: {
        'Authorization': 'Bearer $token',
      },
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      final List<dynamic> comments = data['comments'];

      return comments
          .map((comment) => Map<String, dynamic>.from(comment))
          .toList();
    } else {
      throw Exception(
        data['message'] ?? 'Failed to retrieve comments',
      );
    }
  }

  // Post a comment on a resource
  static Future<Map<String, dynamic>> addResourceComment({
    required String token,
    required int resourceId,
    required String commentText,
  }) async {
    final url = Uri.parse(
      '$baseUrl/api/resources/$resourceId/comments',
    );

    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'commentText': commentText,
      }),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200 || response.statusCode == 201) {
      return Map<String, dynamic>.from(data);
    } else {
      throw Exception(
        data['message'] ?? 'Failed to post comment',
      );
    }
  }

  // Retrieve like and dislike counts for a resource
  static Future<Map<String, dynamic>> getResourceReactions({
    required String token,
    required int resourceId,
  }) async {
    final url = Uri.parse(
      '$baseUrl/api/resources/$resourceId/reactions',
    );

    final response = await http.get(
      url,
      headers: {
        'Authorization': 'Bearer $token',
      },
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return Map<String, dynamic>.from(data);
    } else {
      throw Exception(
        data['message'] ?? 'Failed to retrieve reactions',
      );
    }
  }

  // Submit or update a like/dislike reaction
  static Future<Map<String, dynamic>> reactToResource({
    required String token,
    required int resourceId,
    required String reactionType,
  }) async {
    if (reactionType != 'like' && reactionType != 'dislike') {
      throw Exception('Reaction must be like or dislike');
    }

    final url = Uri.parse(
      '$baseUrl/api/resources/$resourceId/reactions',
    );

    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'reactionType': reactionType,
      }),
    );

    final data = jsonDecode(response.body);

    if (response.statusCode == 200 || response.statusCode == 201) {
      return Map<String, dynamic>.from(data);
    } else {
      throw Exception(
        data['message'] ?? 'Failed to submit reaction',
      );
    }
  }

  // Send a message to the StudyFlow Generative AI Assistant
  static Future<String> sendAiMessage({
    required String token,
    required String message,
    List<Map<String, String>> history = const [],
  }) async {
    final url = Uri.parse('$baseUrl/api/ai/chat');

    final response = await http
        .post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'message': message,
        'history': history,
      }),
    )
        .timeout(const Duration(seconds: 50));

    final data = jsonDecode(response.body);

    if (response.statusCode == 200) {
      final reply = data['reply'];

      if (reply is String && reply.trim().isNotEmpty) {
        return reply.trim();
      }

      throw Exception('The AI returned an empty response.');
    }

    throw Exception(
      data['message'] ?? 'Failed to get an AI response.',
    );
  }

}