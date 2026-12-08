import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../models/vehicle_model.dart';
import '../../models/parking_session_model.dart';
import '../../providers/app_state.dart';
import '../../services/firestore_service.dart';
import '../../utils/app_theme.dart';
import '../vehicle/vehicle_screen.dart';

class ParkingDashboardScreen extends StatefulWidget {
  const ParkingDashboardScreen({super.key});

  @override
  State<ParkingDashboardScreen> createState() =>
      _ParkingDashboardScreenState();
}

class _ParkingDashboardScreenState extends State<ParkingDashboardScreen> {
  final _firestoreService = FirestoreService();
  Timer? _ticker;
  Duration _elapsed = Duration.zero;

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _startTicker(DateTime startTime) {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _elapsed = DateTime.now().difference(startTime));
      }
    });
  }

  String _formatDuration(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final hours = two(d.inHours);
    final minutes = two(d.inMinutes.remainder(60));
    final seconds = two(d.inSeconds.remainder(60));
    return '$hours:$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<AppState>().currentUser?.uid;
    if (uid == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('ParkConnect'),
        actions: [
          IconButton(
            icon: const Icon(Icons.directions_car_outlined),
            tooltip: 'My Vehicles',
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const VehicleScreen())),
          ),
        ],
      ),
      body: StreamBuilder<ParkingSessionModel?>(
        stream: _firestoreService.streamActiveSession(uid),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final session = snapshot.data;

          if (session != null) {
            _startTicker(session.startTime);
            return _ActiveParkingView(
              session: session,
              elapsedText: _formatDuration(_elapsed),
              onEnd: () async {
                await _firestoreService.endParking(session.id, uid);
                _ticker?.cancel();
              },
            );
          } else {
            _ticker?.cancel();
            return _StartParkingView(ownerId: uid);
          }
        },
      ),
    );
  }
}

class _StartParkingView extends StatelessWidget {
  final String ownerId;
  const _StartParkingView({required this.ownerId});

  @override
  Widget build(BuildContext context) {
    final firestoreService = FirestoreService();
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.local_parking, size: 96, color: Colors.grey),
            const SizedBox(height: 16),
            Text('No active parking session',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            const Text(
              'Start a session so visitors scanning your QR code know your vehicle is parked here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.play_arrow),
                label: const Text('Start Parking'),
                onPressed: () => _showStartDialog(context, ownerId, firestoreService),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showStartDialog(
      BuildContext context, String ownerId, FirestoreService service) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => _StartParkingSheet(ownerId: ownerId, service: service),
    );
  }
}

class _StartParkingSheet extends StatefulWidget {
  final String ownerId;
  final FirestoreService service;
  const _StartParkingSheet({required this.ownerId, required this.service});

  @override
  State<_StartParkingSheet> createState() => _StartParkingSheetState();
}

class _StartParkingSheetState extends State<_StartParkingSheet> {
  VehicleModel? _selectedVehicle;
  TimeOfDay? _returnTime;
  final _locationController = TextEditingController();
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: StreamBuilder<List<VehicleModel>>(
        stream: widget.service.streamVehicles(widget.ownerId),
        builder: (context, snapshot) {
          final vehicles = snapshot.data ?? [];
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const SizedBox(
                height: 150, child: Center(child: CircularProgressIndicator()));
          }
          if (vehicles.isEmpty) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('You need to add a vehicle first.'),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const VehicleScreen()));
                  },
                  child: const Text('Add Vehicle'),
                ),
              ],
            );
          }
          _selectedVehicle ??= vehicles.first;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Start Parking', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              DropdownButtonFormField<VehicleModel>(
                value: _selectedVehicle,
                decoration: const InputDecoration(labelText: 'Vehicle'),
                items: vehicles
                    .map((v) => DropdownMenuItem(
                        value: v,
                        child: Text('${v.color} ${v.make} ${v.model} - ${v.plateNumber}')))
                    .toList(),
                onChanged: (v) => setState(() => _selectedVehicle = v),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _locationController,
                decoration: const InputDecoration(
                  labelText: 'Location (optional)',
                  hintText: 'e.g. Block B, Level 2',
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(_returnTime == null
                    ? 'Set expected return time (optional)'
                    : 'Return by ${_returnTime!.format(context)}'),
                trailing: const Icon(Icons.access_time),
                onTap: () async {
                  final time = await showTimePicker(
                      context: context, initialTime: TimeOfDay.now());
                  if (time != null) setState(() => _returnTime = time);
                },
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                icon: const Icon(Icons.play_arrow),
                label: _saving
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : const Text('Start Parking'),
                onPressed: _saving
                    ? null
                    : () async {
                        setState(() => _saving = true);
                        DateTime? expected;
                        if (_returnTime != null) {
                          final now = DateTime.now();
                          expected = DateTime(now.year, now.month, now.day,
                              _returnTime!.hour, _returnTime!.minute);
                        }
                        await widget.service.startParking(
                          ownerId: widget.ownerId,
                          vehicleId: _selectedVehicle!.id,
                          vehicleLabel:
                              '${_selectedVehicle!.color} ${_selectedVehicle!.make} ${_selectedVehicle!.model} - ${_selectedVehicle!.plateNumber}',
                          expectedReturnTime: expected,
                          location: _locationController.text.trim().isEmpty
                              ? null
                              : _locationController.text.trim(),
                        );
                        if (context.mounted) Navigator.pop(context);
                      },
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ActiveParkingView extends StatelessWidget {
  final ParkingSessionModel session;
  final String elapsedText;
  final VoidCallback onEnd;

  const _ActiveParkingView({
    required this.session,
    required this.elapsedText,
    required this.onEnd,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(Icons.directions_car, color: AppTheme.primaryColor),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(session.vehicleLabel,
                            style: Theme.of(context).textTheme.titleMedium),
                      ),
                    ],
                  ),
                  if (session.location != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined, size: 18, color: Colors.grey),
                        const SizedBox(width: 4),
                        Text(session.location!, style: const TextStyle(color: Colors.grey)),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text('Parked for', style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 8),
          Text(
            elapsedText,
            style: const TextStyle(
                fontSize: 48, fontWeight: FontWeight.bold, fontFeatures: [
              FontFeature.tabularFigures(),
            ]),
          ),
          if (session.expectedReturnTime != null) ...[
            const SizedBox(height: 8),
            Text(
              'Expected return: ${DateFormat.jm().format(session.expectedReturnTime!)}',
              style: const TextStyle(color: Colors.grey),
            ),
          ],
          const Spacer(),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.dangerColor),
              icon: const Icon(Icons.stop),
              label: const Text('End Parking'),
              onPressed: () => _confirmEnd(context),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  void _confirmEnd(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('End Parking Session?'),
        content: const Text('Visitors will no longer be able to contact you about this vehicle.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.dangerColor),
            onPressed: () {
              Navigator.pop(context);
              onEnd();
            },
            child: const Text('End Session'),
          ),
        ],
      ),
    );
  }
}
