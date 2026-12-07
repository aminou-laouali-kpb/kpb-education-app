part of '../app_api_client.dart';

/// Catalogue « Cours » (HSK). Routes élève : connexion requise.
mixin _CoursesApi on _ApiClientBase {
  Future<List<CourseSummary>> listCourses() async {
    final response = await _dio.get<Map<String, dynamic>>('/content/courses');
    final raw = response.data?['courses'];
    if (raw is! List) return const <CourseSummary>[];
    return raw
        .whereType<Map>()
        .map((c) => CourseSummary.fromJson(Map<String, dynamic>.from(c)))
        .toList(growable: false);
  }

  Future<CourseDetail> getCourse(String slug) async {
    final response = await _dio.get<Map<String, dynamic>>(
      '/content/courses/${Uri.encodeComponent(slug)}',
    );
    return CourseDetail.fromJson(response.data ?? const <String, dynamic>{});
  }
}
