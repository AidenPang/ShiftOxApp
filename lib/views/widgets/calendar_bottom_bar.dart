import 'package:flutter/material.dart';
import '../../controllers/schedule_controller.dart';
import 'dialogs.dart';

/// 主畫面底部操作列（「新增工時」與「新增記帳」）
class CalendarBottomBar extends StatelessWidget {
  final ScheduleController controller;
  final String dateString;

  const CalendarBottomBar({
    super.key,
    required this.controller,
    required this.dateString,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
        child: Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFD0BCFF),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => showDialog(
                  context: context,
                  builder: (context) => WorkShiftDialog(
                    controller: controller,
                    dateStr: dateString,
                  ),
                ),
                icon: const Icon(Icons.access_time, color: Colors.black),
                label: const Text(
                  '新增工時',
                  style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFFB4A9),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => showDialog(
                  context: context,
                  builder: (context) => ExpenseDialog(
                    controller: controller,
                    dateStr: dateString,
                  ),
                ),
                icon: const Icon(Icons.add_shopping_cart, color: Colors.black),
                label: const Text(
                  '新增記帳',
                  style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
