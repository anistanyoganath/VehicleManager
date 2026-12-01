import 'package:flutter_test/flutter_test.dart';
import 'package:vehiclemanager/core/services/reminder_scheduler.dart';

void main() {
  test('service date interval clamps at the end of shorter months', () {
    expect(
      ReminderSchedulePolicy.serviceReminderAt(
        DateTime(2026, 1, 31),
        ReminderSchedulePolicy.intervalMonths('1 Month'),
      ),
      DateTime(2026, 2, 28, 9),
    );
  });

  test('insurance reminder uses configured lead days and time', () {
    expect(
      ReminderSchedulePolicy.insuranceReminderAt(
        DateTime(2027, 3, 30),
        30,
        '08:45',
      ),
      DateTime(2027, 2, 28, 8, 45),
    );
  });

  test('first service mileage baseline does not move with later readings', () {
    expect(
      ReminderSchedulePolicy.nextServiceMileage(
        latestServiceMileage: null,
        currentMileage: 12000,
        savedInitialMileage: 17000,
      ),
      17000,
    );
    expect(
      ReminderSchedulePolicy.nextServiceMileage(
        latestServiceMileage: 15000,
        currentMileage: 18000,
        savedInitialMileage: 17000,
      ),
      20000,
    );
  });
}
