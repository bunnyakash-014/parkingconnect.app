import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/vehicle_model.dart';
import '../../providers/app_state.dart';
import '../../services/firestore_service.dart';
import '../../utils/validators.dart';

class VehicleScreen extends StatelessWidget {
  const VehicleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<AppState>().currentUser?.uid;
    final firestoreService = FirestoreService();

    if (uid == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('My Vehicles')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddVehicleSheet(context, uid, firestoreService),
        icon: const Icon(Icons.add),
        label: const Text('Add Vehicle'),
      ),
      body: StreamBuilder<List<VehicleModel>>(
        stream: firestoreService.streamVehicles(uid),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          final vehicles = snapshot.data ?? [];
          if (vehicles.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No vehicles yet.\nTap "Add Vehicle" to register your first one.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: vehicles.length,
            itemBuilder: (context, i) {
              final v = vehicles[i];
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Colors.blue.withOpacity(0.1),
                    child: Icon(
                      v.vehicleType == 'Bike'
                          ? Icons.two_wheeler
                          : Icons.directions_car,
                      color: Colors.blue,
                    ),
                  ),
                  title: Text('${v.color} ${v.make} ${v.model}'),
                  subtitle: Text(v.plateNumber),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    onPressed: () => firestoreService.deleteVehicle(v.id),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _showAddVehicleSheet(
      BuildContext context, String uid, FirestoreService service) {
    final formKey = GlobalKey<FormState>();
    final makeController = TextEditingController();
    final modelController = TextEditingController();
    final colorController = TextEditingController();
    final plateController = TextEditingController();
    String vehicleType = 'Car';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: StatefulBuilder(
            builder: (context, setModalState) {
              return Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Add Vehicle',
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      value: vehicleType,
                      decoration: const InputDecoration(labelText: 'Type'),
                      items: ['Car', 'Bike', 'Truck', 'Other']
                          .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                          .toList(),
                      onChanged: (v) =>
                          setModalState(() => vehicleType = v ?? 'Car'),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: makeController,
                      decoration: const InputDecoration(labelText: 'Make (e.g. Honda)'),
                      validator: (v) => Validators.required(v, 'Make'),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: modelController,
                      decoration: const InputDecoration(labelText: 'Model (e.g. Civic)'),
                      validator: (v) => Validators.required(v, 'Model'),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: colorController,
                      decoration: const InputDecoration(labelText: 'Color'),
                      validator: (v) => Validators.required(v, 'Color'),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: plateController,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(labelText: 'License Plate'),
                      validator: (v) => Validators.required(v, 'Plate number'),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: () async {
                        if (!formKey.currentState!.validate()) return;
                        await service.addVehicle(
                          ownerId: uid,
                          make: makeController.text.trim(),
                          model: modelController.text.trim(),
                          color: colorController.text.trim(),
                          plateNumber: plateController.text.trim().toUpperCase(),
                          vehicleType: vehicleType,
                        );
                        if (context.mounted) Navigator.pop(context);
                      },
                      child: const Text('Save Vehicle'),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}
