import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class ProjectionScreen extends StatelessWidget {
  const ProjectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Mocking 7-day forecast for demonstration, matching the Ethereal Mono aesthetics
    final List<Map<String, dynamic>> forecast = [
      {'day': 'Today', 'icon': Icons.wb_sunny_outlined, 'high': 68, 'low': 54},
      {'day': 'Monday', 'icon': Icons.cloud_queue, 'high': 65, 'low': 52},
      {'day': 'Tuesday', 'icon': Icons.grain, 'high': 59, 'low': 48},
      {'day': 'Wednesday', 'icon': Icons.flash_on, 'high': 62, 'low': 50},
      {'day': 'Thursday', 'icon': Icons.wb_sunny_outlined, 'high': 71, 'low': 55},
      {'day': 'Friday', 'icon': Icons.cloud_queue, 'high': 70, 'low': 54},
      {'day': 'Saturday', 'icon': Icons.wb_sunny_outlined, 'high': 74, 'low': 58},
    ];

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 32.0, vertical: 24.0),
      children: [
        Container(
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Colors.black, width: 0.5)),
          ),
          padding: const EdgeInsets.only(bottom: 16),
          margin: const EdgeInsets.bottom(48),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('7-DAY PROJECTION', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
              Icon(Icons.calendar_month, color: Theme.of(context).colorScheme.onSurfaceVariant),
            ],
          ),
        ),
        
        ...forecast.map((day) {
          return Container(
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Colors.black, width: 0.5)),
            ),
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    day['day'].toString().toUpperCase(), 
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(letterSpacing: 2),
                  ),
                ),
                Expanded(
                  flex: 1,
                  child: Icon(day['icon'], color: Colors.black, size: 28),
                ),
                Expanded(
                  flex: 3,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text('${day['high']}', style: Theme.of(context).textTheme.displaySmall),
                      const SizedBox(width: 16),
                      Text('${day['low']}', style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                    ],
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ],
    );
  }
}
