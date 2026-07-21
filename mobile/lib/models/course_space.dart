class CourseFile {
  final String id;
  final String originalName;
  final String storedPath; // relative to backend, e.g. /uploads/xyz.pdf
  CourseFile({required this.id, required this.originalName, required this.storedPath});

  factory CourseFile.fromJson(Map<String, dynamic> j) => CourseFile(
        id: j['id'],
        originalName: j['originalName'],
        storedPath: j['storedPath'],
      );
}

class CourseNote {
  final String id;
  final String text; // produced on-device by Gemma vision OCR
  final String? imageUrl;
  final String addedBy;
  CourseNote({required this.id, required this.text, this.imageUrl, required this.addedBy});

  factory CourseNote.fromJson(Map<String, dynamic> j) => CourseNote(
        id: j['id'],
        text: j['text'] ?? '',
        imageUrl: j['imageUrl'],
        addedBy: j['addedBy'] ?? 'unknown',
      );
}

class CourseSpace {
  final String id;
  final String unitCode;
  final String session;
  final String title;
  final List<CourseFile> files;
  final List<CourseNote> notes;
  bool pinnedOffline; // set true once the client has fully cached this Course Space

  CourseSpace({
    required this.id,
    required this.unitCode,
    required this.session,
    required this.title,
    required this.files,
    required this.notes,
    this.pinnedOffline = false,
  });

  factory CourseSpace.fromJson(Map<String, dynamic> j) => CourseSpace(
        id: j['id'],
        unitCode: j['unitCode'],
        session: j['session'],
        title: j['title'] ?? j['unitCode'],
        files: ((j['files'] ?? []) as List).map((f) => CourseFile.fromJson(f)).toList(),
        notes: ((j['notes'] ?? []) as List).map((n) => CourseNote.fromJson(n)).toList(),
      );
}
