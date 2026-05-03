import 'package:flutter/material.dart';

class LocationsScreen extends StatelessWidget {
  const LocationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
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
              Text('SAVED LOCATIONS', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
              Icon(Icons.add, color: Colors.black),
            ],
          ),
        ),

        // Location Card 1
        _buildLocationCard(context, 'New York, USA', '14:02 EST', 68, Icons.wb_sunny_outlined),
        const SizedBox(height: 24),
        // Location Card 2
        _buildLocationCard(context, 'London, UK', '19:02 GMT', 52, Icons.cloud_queue),
        const SizedBox(height: 24),
        // Location Card 3
        _buildLocationCard(context, 'Tokyo, Japan', '03:02 JST', 61, Icons.grain),
      ],
    );
  }

  Widget _buildLocationCard(BuildContext context, String city, String time, int temp, IconData icon) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.black, width: 0.5),
        color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.3),
      ),
      padding: const EdgeInsets.all(24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(city, style: Theme.of(context).textTheme.bodyLarge),
              const SizedBox(height: 8),
              Text(time, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ],
          ),
          Row(
            children: [
              Icon(icon, size: 32, color: Colors.black),
              const SizedBox(width: 24),
              Text('$temp°', style: Theme.of(context).textTheme.displaySmall),
            ],
          )
        ],
      ),
    );
  }
}
