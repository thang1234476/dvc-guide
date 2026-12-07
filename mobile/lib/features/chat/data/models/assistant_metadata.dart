import 'package:flutter/foundation.dart';

/// Canonical procedure references supplied by Spring Boot, not parsed from text.
@immutable
class AssistantProcedure {
  const AssistantProcedure({
    required this.id,
    required this.code,
    required this.name,
    this.version,
    this.agencyName,
  });
  final int id;
  final String code;
  final String name;
  final int? version;
  final String? agencyName;

  String get displayName => agencyName == null ? name : '$name — $agencyName';

  static AssistantProcedure? tryParse(Object? value) {
    if (value is! Map) return null;
    final id = value['id'];
    final code = value['code'];
    if (id is! int || id <= 0 || code is! String || code.trim().isEmpty) {
      return null;
    }
    final title = value['name'];
    return AssistantProcedure(
      id: id,
      code: code,
      name: title is String && title.trim().isNotEmpty ? title : code,
      version: value['version'] is int ? value['version'] as int : null,
      agencyName:
          value['agencyName'] is String &&
              (value['agencyName'] as String).trim().isNotEmpty
          ? (value['agencyName'] as String).trim()
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'code': code,
    'name': name,
    'version': version,
    'agencyName': agencyName,
  };
}

@immutable
class AssistantForm {
  const AssistantForm({required this.name, required this.url});
  final String name;
  final String url;

  static AssistantForm? tryParse(Object? value) {
    if (value is! Map || value['url'] is! String) return null;
    final url = value['url'] as String;
    final uri = Uri.tryParse(url);
    if (uri == null ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        !['http', 'https'].contains(uri.scheme)) {
      return null;
    }
    final title = value['name'] ?? value['ten'];
    return AssistantForm(
      name: title is String && title.trim().isNotEmpty ? title : 'Mở biểu mẫu',
      url: url,
    );
  }

  Map<String, dynamic> toJson() => {'name': name, 'url': url};
}

@immutable
class AssistantMetadata {
  const AssistantMetadata({
    this.state,
    this.flow,
    this.answerScope,
    this.detailsHint,
    this.procedures = const [],
    this.options = const [],
    this.related = const [],
    this.forms = const [],
  });
  final String? state;
  final String? flow;
  final String? answerScope;
  final String? detailsHint;
  final List<AssistantProcedure> procedures;
  final List<AssistantProcedure> options;
  final List<AssistantProcedure> related;
  final List<AssistantForm> forms;

  factory AssistantMetadata.fromJson(Map<String, dynamic> json) {
    String? text(String key) =>
        json[key] is String ? json[key] as String : null;
    List<AssistantProcedure> refs(String key) => List.unmodifiable(
      (json[key] is List ? json[key] as List : const [])
          .map(AssistantProcedure.tryParse)
          .whereType<AssistantProcedure>(),
    );
    return AssistantMetadata(
      state: text('state'),
      flow: text('flow'),
      answerScope: text('answerScope'),
      detailsHint: text('detailsHint'),
      procedures: refs('procedures'),
      options: refs('options'),
      related: refs('related'),
      forms: List.unmodifiable(
        (json['forms'] is List ? json['forms'] as List : const [])
            .map(AssistantForm.tryParse)
            .whereType<AssistantForm>(),
      ),
    );
  }

  Map<String, dynamic> toJson() => {
    'state': state,
    'flow': flow,
    'answerScope': answerScope,
    'detailsHint': detailsHint,
    'procedures': procedures.map((p) => p.toJson()).toList(),
    'options': options.map((p) => p.toJson()).toList(),
    'related': related.map((p) => p.toJson()).toList(),
    'forms': forms.map((f) => f.toJson()).toList(),
  };
}
