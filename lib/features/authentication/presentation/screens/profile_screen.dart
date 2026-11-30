import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/storage/web_storage.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../../orders/presentation/controllers/orders_controller.dart';
import '../../../products/presentation/controllers/products_controller.dart';
import '../controllers/auth_controller.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Get.find<AuthController>();
    final orders = Get.find<OrdersController>();
    final products = Get.find<ProductsController>();

    return Scaffold(
      appBar: AppBar(title: const Text('Profile & Backups')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: ResponsivePageContainer(
          maxWidth: 760,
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
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Spreadsheet & JSON Backup',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Project: ninth-territory-398913  •  ${orders.orders.length} orders  •  ${products.products.length} products',
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.black54,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Download CSV spreadsheets (for Excel / Google Sheets) or JSON backups.',
                          style: TextStyle(fontSize: 12, color: Colors.black54),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            FilledButton.tonalIcon(
                              onPressed: () => _exportFile(
                                context,
                                filename: 'nila-orders-${_dateTag()}.csv',
                                content: orders.exportOrdersCsv(),
                                mimeType: 'text/csv;charset=utf-8',
                                label: 'Orders Spreadsheet (CSV)',
                              ),
                              icon: const Icon(Icons.table_chart_outlined),
                              label: const Text('Orders Spreadsheet (.csv)'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => _exportFile(
                                context,
                                filename: 'nila-orders-${_dateTag()}.json',
                                content: orders.exportOrdersJson(),
                                mimeType: 'application/json;charset=utf-8',
                                label: 'Orders JSON',
                              ),
                              icon: const Icon(Icons.code_outlined),
                              label: const Text('Orders JSON (.json)'),
                            ),
                            FilledButton.tonalIcon(
                              onPressed: () => _exportFile(
                                context,
                                filename: 'nila-products-${_dateTag()}.csv',
                                content: products.exportProductsCsv(),
                                mimeType: 'text/csv;charset=utf-8',
                                label: 'Products Spreadsheet (CSV)',
                              ),
                              icon: const Icon(Icons.grid_on_outlined),
                              label: const Text('Products Spreadsheet (.csv)'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => _exportFile(
                                context,
                                filename: 'nila-products-${_dateTag()}.json',
                                content: products.exportProductsJson(),
                                mimeType: 'application/json;charset=utf-8',
                                label: 'Products JSON',
                              ),
                              icon: const Icon(Icons.data_object_outlined),
                              label: const Text('Products JSON (.json)'),
                            ),
                            FilledButton.icon(
                              onPressed: () {
                                final ordersMap = jsonDecode(
                                  orders.exportOrdersJson(),
                                ) as Map<String, dynamic>;
                                final productsMap = jsonDecode(
                                  products.exportProductsJson(),
                                ) as Map<String, dynamic>;
                                final combined =
                                    const JsonEncoder.withIndent('  ').convert({
                                  'app': AppConstants.appName,
                                  'exportedAt':
                                      DateTime.now().toIso8601String(),
                                  'orders': ordersMap['orders'],
                                  'products': productsMap['products'],
                                });
                                _exportFile(
                                  context,
                                  filename:
                                      'nila-full-backup-${_dateTag()}.json',
                                  content: combined,
                                  mimeType: 'application/json;charset=utf-8',
                                  label: 'Full Backup JSON',
                                );
                              },
                              icon: const Icon(Icons.download_outlined),
                              label: const Text('Full Backup (.json)'),
                            ),
                          ],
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

  String _dateTag() => DateFormat('yyyy-MM-dd').format(DateTime.now());

  Future<void> _exportFile(
    BuildContext context, {
    required String filename,
    required String content,
    required String mimeType,
    required String label,
  }) async {
    if (downloadTextFile(filename, content, mimeType: mimeType)) {
      Get.snackbar('Backup exported', 'Downloaded $filename');
      return;
    }
    await Clipboard.setData(ClipboardData(text: content));
    if (context.mounted) {
      Get.snackbar('Copied', '$label copied to clipboard.');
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
