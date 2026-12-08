import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../models/parking_session_model.dart';
import '../../providers/app_state.dart';
import '../../services/firestore_service.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<AppState>().currentUser?.uid;
    final firestoreService = FirestoreService();

    if (uid == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Parking History')),
      body: StreamBuilder<List<ParkingSessionModel>>(
        stream: firestoreService.streamHistory(uid),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error loading history: ${snapshot.error}'));
          }
          final sessions = snapshot.data ?? [];
          if (sessions.isEmpty) {
            return const Center(child: Text('No parking history yet.'));
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: sessions.length,
            itemBuilder: (context, i) {
              final s = sessions[i];
              final isActive = s.status == ParkingStatus.active;
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: isActive
                        ? Colors.green.withOpacity(0.15)
                        : Colors.grey.withOpacity(0.15),
                    child: Icon(
                      isActive ? Icons.play_circle_outline : Icons.check_circle_outline,
                      color: isActive ? Colors.green : Colors.grey,
                    ),
                  ),
                  title: Text(s.vehicleLabel),
                  subtitle: Text(
                    '${DateFormat.yMMMd().add_jm().format(s.startTime)}'
                    '${s.endTime != null ? ' → ${DateFormat.jm().format(s.endTime!)}' : ' (ongoing)'}',
                  ),
                  trailing: Text(
                    _durationLabel(s.elapsed),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  String _durationLabel(Duration d) {
    if (d.inHours > 0) return '${d.inHours}h ${d.inMinutes.remainder(60)}m';
    return '${d.inMinutes}m';
  }
}
