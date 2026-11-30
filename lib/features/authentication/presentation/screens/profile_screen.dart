import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/storage/web_storage.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../../orders/presentation/controllers/orders_controller.dart';
import '../controllers/auth_controller.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Get.find<AuthController>();
    final orders = Get.find<OrdersController>();

    return Scaffold(
      appBar: AppBar(title: const Text('Profile & Account')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: ResponsivePageContainer(
          maxWidth: 720,
          child: Obx(
            () => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Row(
                      children: [
                        const CircleAvatar(
                          radius: 28,
                          backgroundColor: AppTheme.paleGreen,
                          child: Icon(
                            Icons.admin_panel_settings_outlined,
                            color: AppTheme.darkGreen,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Single-Admin Account',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                auth.adminEmail.value.isNotEmpty
                                    ? auth.adminEmail.value
                                    : 'Signed in',
                                style: const TextStyle(
                                  color: AppTheme.darkGreen,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              if (auth.adminUid.value.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'UID: ${auth.adminUid.value}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.black54,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Connected Firebase Project',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Project ID: ninth-territory-398913 (nilahomecare)',
                          style: TextStyle(fontSize: 13),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Orders synced: ${orders.orders.length}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.black54,
                          ),
                        ),
                        const SizedBox(height: 14),
                        OutlinedButton.icon(
                          onPressed: () => _exportOrders(context, orders),
                          icon: const Icon(Icons.download_outlined),
                          label: const Text('Export orders JSON backup'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: () => _confirmLogout(auth),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFB71C1C),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  icon: const Icon(Icons.logout),
                  label: const Text('Logout'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _exportOrders(
    BuildContext context,
    OrdersController orders,
  ) async {
    final jsonString = orders.exportOrdersJson();
    final dateTag = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final filename = 'nila-orders-$dateTag.json';
    if (downloadJsonFile(filename, jsonString)) {
      Get.snackbar('Exported', 'Downloaded $filename');
      return;
    }
    await Clipboard.setData(ClipboardData(text: jsonString));
    if (context.mounted) {
      Get.snackbar('Copied', 'Orders JSON backup copied to clipboard.');
    }
  }

  Future<void> _confirmLogout(AuthController auth) async {
    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Sign out'),
        content: const Text(
          'Are you sure you want to log out of the Nila Home Care admin portal?',
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Get.back(result: true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await auth.logout();
    }
  }
}
