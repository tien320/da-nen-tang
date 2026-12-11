import '../../../core/network/api_client.dart';
import '../../grocery/data/grocery_models.dart';

class AdminRepository {
  const AdminRepository({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  // TODO(API): GET /admin/users/ — confirm pagination and user fields.
  Future<List<Map<String, dynamic>>> getUsers() async {
    return jsonRecords(
      await _api.getData('admin/users/'),
      keys: const ['users', 'items'],
    );
  }

  // TODO(API): PUT /admin/users/{userId}/status/ — confirm status payload.
  Future<void> setUserBlocked({
    required String userId,
    required bool blocked,
  }) async {
    await _api.putData(
      'admin/users/${Uri.encodeComponent(userId)}/status/',
      data: {'blocked': blocked},
    );
  }

  // TODO(API): GET /admin/categories/ — confirm category response fields.
  Future<List<Map<String, dynamic>>> getCategories() async {
    return jsonRecords(
      await _api.getData('admin/categories/'),
      keys: const ['categories', 'items'],
    );
  }

  // TODO(API): POST /admin/categories/ — confirm category payload.
  Future<void> createCategory({required String name}) async {
    await _api.postData('admin/categories/', data: {'name': name});
  }

  // TODO(API): PUT /admin/categories/{categoryId}/ — confirm category payload.
  Future<void> updateCategory({
    required String categoryId,
    required String name,
  }) async {
    await _api.putData(
      'admin/categories/${Uri.encodeComponent(categoryId)}/',
      data: {'name': name},
    );
  }

  // TODO(API): DELETE /admin/categories/{categoryId}/.
  Future<void> deleteCategory(String categoryId) async {
    await _api
        .deleteData('admin/categories/${Uri.encodeComponent(categoryId)}/');
  }

  // TODO(API): GET /admin/units/ — confirm unit response fields.
  Future<List<Map<String, dynamic>>> getUnits() async {
    return jsonRecords(
      await _api.getData('admin/units/'),
      keys: const ['units', 'items'],
    );
  }

  // TODO(API): POST /admin/units/ — confirm unit payload.
  Future<void> createUnit({required String name}) async {
    await _api.postData('admin/units/', data: {'name': name});
  }

  // TODO(API): PUT /admin/units/{unitId}/ — confirm unit payload.
  Future<void> updateUnit({
    required String unitId,
    required String name,
  }) async {
    await _api.putData(
      'admin/units/${Uri.encodeComponent(unitId)}/',
      data: {'name': name},
    );
  }

  // TODO(API): DELETE /admin/units/{unitId}/.
  Future<void> deleteUnit(String unitId) async {
    await _api.deleteData('admin/units/${Uri.encodeComponent(unitId)}/');
  }

  // TODO(API): GET /admin/logs/ — confirm filters and log response fields.
  Future<List<Map<String, dynamic>>> getSystemLogs() async {
    return jsonRecords(
      await _api.getData('admin/logs/'),
      keys: const ['logs', 'items'],
    );
  }
}
