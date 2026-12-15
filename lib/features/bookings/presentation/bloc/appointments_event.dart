abstract class AppointmentsEvent {
  const AppointmentsEvent();
}

class LoadAppointmentsEvent extends AppointmentsEvent {
  const LoadAppointmentsEvent();
}

class ResetAppointmentsEvent extends AppointmentsEvent {
  const ResetAppointmentsEvent();
}
