import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../app/router/app_router.dart';
import '../../../../core/services/url_launcher_service.dart';
import '../../data/models/assistant_metadata.dart';

/// Uses canonical database IDs. Does not search for codes or parse model text.
class AssistantDetails extends ConsumerWidget {
  const AssistantDetails({
    super.key,
    required this.data,
    this.onSelect,
    this.busy = false,
    this.sourceUnavailable = false,
  });
  final AssistantMetadata data;
  final ValueChanged<AssistantProcedure>? onSelect;
  final bool busy;
  final bool sourceUnavailable;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    Widget reference(AssistantProcedure p) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: OutlinedButton(
        key: ValueKey('procedure-detail-${p.id}'),
        onPressed: () => context.push(AppRoutes.procedureDetailPath(p.id)),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              const Icon(Icons.description_outlined, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.code,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text(p.name, softWrap: true),
                    if (p.agencyName != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Cơ quan thực hiện: ${p.agencyName}',
                        softWrap: true,
                      ),
                    ],
                    const SizedBox(height: 4),
                    const Text('Xem chi tiết'),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (data.answerScope == 'overview') ...[
          const SizedBox(height: 8),
          Text(
            'Bản tóm tắt — xem chi tiết để đọc đầy đủ điều kiện và lưu ý.',
            style: theme.textTheme.bodySmall,
          ),
        ],
        if (data.detailsHint?.isNotEmpty ?? false) ...[
          const SizedBox(height: 8),
          Text(data.detailsHint!, style: theme.textTheme.bodySmall),
        ],
        if (sourceUnavailable) ...[
          const SizedBox(height: 8),
          Text(
            'Nguồn của câu trả lời này không còn khả dụng. Bạn có thể hỏi lại để kiểm tra dữ liệu mới.',
            style: theme.textTheme.bodySmall,
          ),
        ],
        ...data.procedures.map(reference),
        if (data.options.isNotEmpty) ...[
          const SizedBox(height: 10),
          const Text('Chọn thủ tục phù hợp:'),
          ...data.options.map(
            (p) => Padding(
              padding: const EdgeInsets.only(top: 6),
              child: OutlinedButton(
                key: ValueKey('procedure-choice-${p.id}'),
                onPressed: busy || onSelect == null ? null : () => onSelect!(p),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${p.code} — ${p.name}', softWrap: true),
                      if (p.agencyName != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Cơ quan thực hiện: ${p.agencyName}',
                          softWrap: true,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
        if (data.related.isNotEmpty) ...[
          const SizedBox(height: 10),
          const Text('Thủ tục liên quan để tham khảo:'),
          ...data.related.map(reference),
        ],
        ...data.forms.map(
          (f) => Padding(
            padding: const EdgeInsets.only(top: 8),
            child: OutlinedButton.icon(
              onPressed: () async {
                final uri = Uri.tryParse(f.url);
                final safe =
                    uri != null &&
                    uri.host.isNotEmpty &&
                    ['https', 'http'].contains(uri.scheme);
                final opened =
                    safe &&
                    await ref.read(urlLauncherServiceProvider).open(uri);
                if (!opened && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Không mở được biểu mẫu. Vui lòng thử lại.',
                      ),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.download_outlined, size: 18),
              label: Text(f.name, softWrap: true),
            ),
          ),
        ),
      ],
    );
  }
}
