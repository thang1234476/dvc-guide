import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:dvc_guide_mobile/shared/enums/procedure_enums.dart';

part 'locality_model.freezed.dart';
part 'locality_model.g.dart';

@freezed
class Locality with _$Locality {
  const factory Locality({
    required int id,
    String? code,
    required String name,
    required CapCoQuan level,
    int? parentId,
  }) = _Locality;

  factory Locality.fromJson(Map<String, dynamic> json) =>
      _$LocalityFromJson(json);
}

@freezed
class LocalitySelection with _$LocalitySelection {
  const LocalitySelection._();

  const factory LocalitySelection({
    required int id,
    required String name,
    required CapCoQuan level,
    int? parentId,
    String? parentName,
  }) = _LocalitySelection;

  factory LocalitySelection.fromJson(Map<String, dynamic> json) =>
      _$LocalitySelectionFromJson(json);

  String get displayLabel {
    final parent = parentName?.trim();
    if (parent != null && parent.isNotEmpty) {
      return '$name, $parent';
    }
    return name;
  }
}

class ResolvedLocality {
  final int id;
  final String label;
  final bool isFallback;
  final int? provinceId;

  const ResolvedLocality({
    required this.id,
    required this.label,
    this.isFallback = false,
    this.provinceId,
  });
}
