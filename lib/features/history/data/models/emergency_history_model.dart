import 'package:intl/intl.dart';
import '../../domain/entities/emergency_history_entity.dart';

class EmergencyHistoryModel {
  final String id;
  final DateTime createdAt;
  final String address;
  final String? conductorName;
  final String? companyName;
  final String emergencyType; // critica | urgente | traslado
  final double amount;
  final String status; // completed | cancelled | in_progress

  const EmergencyHistoryModel({
    required this.id,
    required this.createdAt,
    required this.address,
    this.conductorName,
    this.companyName,
    required this.emergencyType,
    required this.amount,
    required this.status,
  });

  factory EmergencyHistoryModel.fromJson(Map<String, dynamic> json) {
    return EmergencyHistoryModel(
      id: json['id'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      address: json['address'] as String? ?? 'Sin dirección',
      conductorName: json['conductor']?['name'] as String?,
      companyName: json['company']?['name'] as String?,
      emergencyType: json['type'] as String? ?? 'urgente',
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      status: json['status'] as String? ?? 'completed',
    );
  }

  EmergencyHistoryEntity toEntity() {
    final formatter = DateFormat('dd/MM/yyyy HH:mm', 'es_PE');
    return EmergencyHistoryEntity(
      id: id,
      formattedDate: formatter.format(createdAt),
      address: address,
      conductorName: conductorName,
      companyName: companyName,
      emergencyType: emergencyType,
      amount: amount,
      status: status,
    );
  }
}
