import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hive/hive.dart';
import 'package:provider/provider.dart';
import 'package:vehiclemanager/core/theme/app_colors.dart';
import 'package:vehiclemanager/core/utils/ads/banner_ad.dart';
import 'package:vehiclemanager/core/services/reminder_scheduler.dart';
import 'package:vehiclemanager/data/local_db/hive_service.dart';
import 'package:vehiclemanager/data/models/vehicle_model.dart';
import 'package:vehiclemanager/features/service/service_controller.dart';
import 'package:vehiclemanager/routes/app_routes.dart';
import '../vehicles/vehicle_controller.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  static const _readIdsKey = 'readVehicleNotificationIds';
  static const _dismissedIdsKey = 'dismissedVehicleNotificationIds';
  late final Box _settingsBox;
  late final Set<String> _readIds;
  late final Set<String> _dismissedIds;

  @override
  void initState() {
    super.initState();
    _settingsBox = Hive.box(HiveService.settingsBox);
    _readIds = _readIdsFrom(_settingsBox.get(_readIdsKey));
    _dismissedIds = _readIdsFrom(_settingsBox.get(_dismissedIdsKey));
  }

  List<_VehicleNotification> _buildNotifications(
    List<VehicleModel> vehicles,
    ServiceController serviceController,
  ) {
    final notifications = <_VehicleNotification>[];
    for (final vehicle in vehicles) {
      final services = serviceController.getServicesByVehicleId(vehicle.id);
      if (services.isEmpty) {
        notifications.add(
          _VehicleNotification(
            id: 'no-service:${vehicle.id}',
            vehicleId: vehicle.id,
            type: _NotificationType.info,
            title: 'No service records',
            subtitle: '${vehicle.brand} ${vehicle.model}: add service history.',
            icon: Icons.info_outline,
            color: AppColors.info,
          ),
        );
        continue;
      }

      final latestService = services.reduce(
        (a, b) => a.serviceDate.isAfter(b.serviceDate) ? a : b,
      );
      final dueKm =
          latestService.mileageAtService +
          ReminderSchedulePolicy.serviceIntervalKm -
          vehicle.currentMileage;
      if (dueKm <= 0) {
        notifications.add(
          _VehicleNotification(
            id: 'service-overdue:${vehicle.id}:${latestService.id}',
            vehicleId: vehicle.id,
            type: _NotificationType.danger,
            title: 'Service Overdue',
            subtitle:
                '${vehicle.brand} ${vehicle.model} is ${-dueKm} km overdue',
            icon: Icons.warning_amber_rounded,
            color: AppColors.danger,
          ),
        );
      } else if (dueKm <= 500) {
        notifications.add(
          _VehicleNotification(
            id: 'service-due:${vehicle.id}:${latestService.id}',
            vehicleId: vehicle.id,
            type: _NotificationType.warning,
            title: 'Service Due Soon',
            subtitle: '${vehicle.brand} ${vehicle.model} due in $dueKm km',
            icon: Icons.build_circle_outlined,
            color: AppColors.warning,
          ),
        );
      }
    }
    return notifications;
  }

  Future<void> _markAllAsRead() async {
    final notifications = _buildNotifications(
      context.read<VehicleController>().vehicles,
      context.read<ServiceController>(),
    ).where((item) => !_dismissedIds.contains(item.id));
    final ids = notifications.map((item) => item.id).toList();
    if (ids.every(_readIds.contains)) return;
    setState(() => _readIds.addAll(ids));
    await _persistNotificationState();
  }

  Future<void> _dismiss(_VehicleNotification notification) async {
    setState(() => _dismissedIds.add(notification.id));
    await _persistNotificationState();
  }

  Future<void> _persistNotificationState() async {
    try {
      await _settingsBox.putAll({
        _readIdsKey: _serializeIds(_readIds),
        _dismissedIdsKey: _serializeIds(_dismissedIds),
      });
    } on HiveError catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save notification state: $error')),
      );
    }
  }

  Set<String> _readIdsFrom(Object? value) {
    if (value is String) {
      return value.isEmpty ? <String>{} : value.split('\n').toSet();
    }
    return value is List ? value.whereType<String>().toSet() : <String>{};
  }

  String _serializeIds(Set<String> ids) {
    final sortedIds = ids.toList()..sort();
    return sortedIds.join('\n');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Notifications',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
        ),
        backgroundColor: AppColors.primary,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Mark all as read',
            icon: const Icon(Icons.done_all_outlined),
            onPressed: _markAllAsRead,
          ),
        ],
      ),
      body: Consumer2<VehicleController, ServiceController>(
        builder: (context, vehicleController, serviceController, child) {
          final notifications = _buildNotifications(
            vehicleController.vehicles,
            serviceController,
          ).where((item) => !_dismissedIds.contains(item.id)).toList();

          if (notifications.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.notifications_none_outlined,
                      size: 64,
                      color: AppColors.primary.withOpacity(0.5),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'All caught up!',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'No notifications at this time.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: notifications.length,
            itemBuilder: (context, index) {
              final item = notifications[index];
              return _buildNotificationCard(context, item);
            },
          );
        },
      ),
      bottomNavigationBar: const BannerAdvert(),
    );
  }

  Widget _buildNotificationCard(
    BuildContext context,
    _VehicleNotification item,
  ) {
    final isRead = _readIds.contains(item.id);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        elevation: 0,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () =>
              context.push(AppRoutes.vehicleDetailPath(item.vehicleId)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Icon with gradient background
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        item.color.withOpacity(0.2),
                        item.color.withOpacity(0.1),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(item.icon, color: item.color, size: 24),
                ),
                const SizedBox(width: 16),

                // Content
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.title,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (!isRead)
                            Icon(Icons.circle, size: 8, color: item.color)
                          else
                            Text(
                              'Read',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textHint,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.subtitle,
                        style: TextStyle(
                          fontSize: 14,
                          color: AppColors.textSecondary,
                          height: 1.4,
                        ),
                      ),

                      // Action buttons based on notification type
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Row(
                          children: [
                            if (item.type != _NotificationType.info) ...[
                              _buildActionChip(
                                'Schedule Service',
                                Icons.calendar_today,
                                AppColors.primary,
                                () => context.push(
                                  AppRoutes.addServicePath(item.vehicleId),
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            _buildActionChip(
                              'Dismiss',
                              Icons.close,
                              AppColors.textSecondary,
                              () => _dismiss(item),
                              isOutlined: true,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionChip(
    String label,
    IconData icon,
    Color color,
    VoidCallback onTap, {
    bool isOutlined = false,
  }) {
    return Material(
      color: isOutlined ? Colors.transparent : color.withOpacity(0.1),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            border: isOutlined
                ? Border.all(color: AppColors.textHint.withOpacity(0.3))
                : null,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 14,
                color: isOutlined ? AppColors.textSecondary : color,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: isOutlined ? AppColors.textSecondary : color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _NotificationType { info, warning, danger }

class _VehicleNotification {
  final String id;
  final int vehicleId;
  final _NotificationType type;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;

  const _VehicleNotification({
    required this.id,
    required this.vehicleId,
    required this.type,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
  });
}
