import '../../../core/network/api_client.dart';
import '../../grocery/data/grocery_models.dart';

class GroupRepository {
  const GroupRepository({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  // TODO(API): GET /group/ — confirm no-group response shape.
  Future<Map<String, dynamic>> getGroup() async {
    return jsonMap(await _api.getData('group/'));
  }

  // TODO(API): POST /group/ — confirm group creation fields.
  Future<void> createGroup({required String name}) async {
    await _api.postData('group/', data: {'name': name});
  }

  // TODO(API): GET /group/members/ — confirm member response fields.
  Future<List<Map<String, dynamic>>> getMembers() async {
    return jsonRecords(
      await _api.getData('group/members/'),
      keys: const ['members', 'items'],
    );
  }

  // TODO(API): POST /group/members/ — confirm username/invite contract.
  Future<void> addMember({required String username}) async {
    await _api.postData(
      'group/members/',
      data: {'username': username},
    );
  }

  // TODO(API): DELETE /group/members/{memberId}/ — confirm member identifier.
  Future<void> removeMember(String memberId) async {
    await _api.deleteData('group/members/${Uri.encodeComponent(memberId)}/');
  }
}
