class EmergencyHistoryEntity {
  final String id;
  final String formattedDate;
  final String address;
  final String? conductorName;
  final String? companyName;
  final String emergencyType; // critica | urgente | traslado
  final double amount;
  final String status;

  const EmergencyHistoryEntity({
    required this.id,
    required this.formattedDate,
    required this.address,
    this.conductorName,
    this.companyName,
    required this.emergencyType,
    required this.amount,
    required this.status,
  });

  String get typeLabel {
    switch (emergencyType) {
      case 'critica':
        return 'Crítica';
      case 'traslado':
        return 'Traslado';
      case 'urgente':
      default:
        return 'Urgente';
    }
  }

  String get statusLabel {
    switch (status) {
      case 'completed':
        return 'Completado';
      case 'cancelled':
        return 'Cancelado';
      case 'in_progress':
        return 'En curso';
      default:
        return status;
    }
  }

  String get formattedAmount => 'S/ ${amount.toStringAsFixed(2)}';
}
