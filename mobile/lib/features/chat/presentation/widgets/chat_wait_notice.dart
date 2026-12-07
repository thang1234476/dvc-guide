import 'dart:async';
import 'package:flutter/material.dart';
import 'typing_indicator.dart';

class ChatWaitNotice extends StatefulWidget {
  const ChatWaitNotice({super.key});
  @override
  State<ChatWaitNotice> createState() => _ChatWaitNoticeState();
}

class _ChatWaitNoticeState extends State<ChatWaitNotice> {
  final _elapsed = Stopwatch();
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    _elapsed.start();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _elapsed.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const TypingIndicator(),
      const SizedBox(height: 6),
      Text(
        'Đang tìm nguồn và chuẩn bị câu trả lời. Có thể mất vài phút.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
      if (_elapsed.elapsed.inSeconds >= 5)
        Text(
          'Đã chờ ${_elapsed.elapsed.inSeconds} giây',
          style: Theme.of(context).textTheme.bodySmall,
        ),
    ],
  );
}
