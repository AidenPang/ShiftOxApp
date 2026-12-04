import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import '../../controllers/schedule_controller.dart';

/// 含排班與收支彩色圓點標記的月曆元件
class ShiftCalendarView extends StatelessWidget {
  final ScheduleController controller;
  final DateTime selectedDay;
  final DateTime focusedDay;
  final CalendarFormat calendarFormat;
  final void Function(CalendarFormat format) onFormatChanged;
  final void Function(DateTime focusedDay) onPageChanged;
  final void Function(DateTime selectedDay, DateTime focusedDay) onDaySelected;

  const ShiftCalendarView({
    super.key,
    required this.controller,
    required this.selectedDay,
    required this.focusedDay,
    required this.calendarFormat,
    required this.onFormatChanged,
    required this.onPageChanged,
    required this.onDaySelected,
  });

  String _formatDate(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  Color _markerColor(CalendarMarkerType type) {
    switch (type) {
      case CalendarMarkerType.shift:
        return const Color(0xFFD0BCFF);
      case CalendarMarkerType.expense:
        return const Color(0xFFFF8A80);
      case CalendarMarkerType.income:
        return const Color(0xFF69F0AE);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TableCalendar<CalendarMarkerType>(
          firstDay: DateTime.utc(2026, 1, 1),
          lastDay: DateTime.utc(2030, 12, 31),
          focusedDay: focusedDay,
          selectedDayPredicate: (day) => isSameDay(selectedDay, day),
          calendarFormat: calendarFormat,
          availableCalendarFormats: const {
            CalendarFormat.month: '收起單週',
            CalendarFormat.week: '展開全部',
          },
          eventLoader: (day) => controller.getMarkersForDate(_formatDate(day)),
          onFormatChanged: onFormatChanged,
          onPageChanged: onPageChanged,
          onDaySelected: onDaySelected,
          calendarStyle: CalendarStyle(
            todayDecoration: BoxDecoration(
              color: Theme.of(context).primaryColorLight,
              shape: BoxShape.circle,
            ),
            selectedDecoration: BoxDecoration(
              color: Theme.of(context).primaryColor,
              shape: BoxShape.circle,
            ),
          ),
          calendarBuilders: CalendarBuilders(
            markerBuilder: (context, day, events) {
              if (events.isEmpty) return const SizedBox.shrink();
              return Positioned(
                bottom: 4,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: events
                      .map(
                        (type) => Container(
                          width: 6,
                          height: 6,
                          margin: const EdgeInsets.symmetric(horizontal: 1.5),
                          decoration: BoxDecoration(
                            color: _markerColor(type),
                            shape: BoxShape.circle,
                          ),
                        ),
                      )
                      .toList(),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              _LegendDot(color: Color(0xFFD0BCFF), label: '上班'),
              SizedBox(width: 14),
              _LegendDot(color: Color(0xFFFF8A80), label: '支出'),
              SizedBox(width: 14),
              _LegendDot(color: Color(0xFF69F0AE), label: '收入'),
            ],
          ),
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
      ],
    );
  }
}
