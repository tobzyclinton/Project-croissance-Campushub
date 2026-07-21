import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/course_space.dart';

/// Talks to the CampusHub backend. Every call here should be treated as
/// "best effort, online only" — the app must remain fully usable when these
/// calls fail, falling back to whatever's cached in LocalStore.
class ApiService {
  // Point this at your machine's LAN IP when testing on a physical device,
  // e.g. http://192.168.1.42:4000 — localhost only works on an emulator.
  static const String baseUrl = 'http://localhost:4000';

  Future<CourseSpace> createCourseSpace({
    required String unitCode,
    required String session,
    required String title,
    required String createdBy,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/course-spaces'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'unitCode': unitCode,
        'session': session,
        'title': title,
        'createdBy': createdBy,
      }),
    );
    return CourseSpace.fromJson(jsonDecode(res.body));
  }

  Future<List<CourseSpace>> listCourseSpaces({String? unitCode}) async {
    final uri = Uri.parse('$baseUrl/course-spaces').replace(
      queryParameters: unitCode != null ? {'unitCode': unitCode} : null,
    );
    final res = await http.get(uri);
    final list = jsonDecode(res.body) as List;
    return list.map((j) => CourseSpace.fromJson(j)).toList();
  }

  /// Uploads an official file (PDF/slide) — the raw file, not OCR text.
  Future<CourseFile> uploadFile({
    required String courseSpaceId,
    required String filePath,
    required String fileName,
  }) async {
    final uri = Uri.parse('$baseUrl/course-spaces/$courseSpaceId/files');
    final request = http.MultipartRequest('POST', uri)
      ..files.add(await http.MultipartFile.fromPath('file', filePath, filename: fileName));
    final streamed = await request.send();
    final res = await http.Response.fromStream(streamed);
    if (res.statusCode != 201) {
      throw Exception('Upload failed: ${res.statusCode} ${res.body}');
    }
    return CourseFile.fromJson(jsonDecode(res.body));
  }

  Future<CourseSpace> getCourseSpace(String id) async {
    final res = await http.get(Uri.parse('$baseUrl/course-spaces/$id'));
    if (res.statusCode != 200) throw Exception('Course Space not found');
    return CourseSpace.fromJson(jsonDecode(res.body));
  }

  Future<Map<String, dynamic>> offlineManifest(String courseSpaceId) async {
    final res = await http.get(Uri.parse('$baseUrl/course-spaces/$courseSpaceId/offline-manifest'));
    return jsonDecode(res.body);
  }

  /// Uploads a note whose text was ALREADY produced on-device by Gemma vision OCR.
  /// The server never runs the OCR — it just stores the result + original image.
  Future<void> syncNote({
    required String courseSpaceId,
    required String text,
    required String addedBy,
  }) async {
    await http.post(
      Uri.parse('$baseUrl/course-spaces/$courseSpaceId/notes'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'text': text, 'addedBy': addedBy}),
    );
  }

  Future<Map<String, dynamic>> createTimetable({
    required String ownerId,
    required String title,
    required List<Map<String, dynamic>> entries,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/timetables'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'ownerId': ownerId, 'title': title, 'entries': entries}),
    );
    return jsonDecode(res.body);
  }

  Future<Map<String, dynamic>> adoptTimetable({
    required String shareCode,
    required String newOwnerId,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/timetables/share/$shareCode/adopt'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'newOwnerId': newOwnerId}),
    );
    return jsonDecode(res.body);
  }
}
