import 'package:flutter/material.dart';

/// Màn hình chính trên máy con (người phụ trách: Khánh).
/// Bản tạm: sau này hiển thị thời gian còn lại, nút xin thêm giờ (FR-11) và SOS.
class ChildHomeScreen extends StatelessWidget {
  const ChildHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Máy của con')),
      body: const Center(child: Text('Hôm nay còn lại: -- phút')),
    );
  }
}
