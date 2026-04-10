class SocketEvents {
  // Eventos que el cliente EMITE al servidor
  static const updateLocation = 'update_location';
  static const joinEmergency = 'join_emergency';
  static const leaveEmergency = 'leave_emergency';

  // Eventos que el servidor EMITE al cliente
  static const emergencyAssigned = 'emergency_assigned';
  static const ambulanceLocation = 'ambulance_location';
  static const statusChange = 'status_change';
  static const noAmbulance = 'no_ambulance_available';
  static const newEmergency = 'new_emergency';
  static const trafficPriorityActive = 'traffic_priority_active';

  // Estados del conductor
  static const statusArrived = 'arrived';
  static const statusCompleted = 'completed';
  static const statusEnRoute = 'en_route';
}
