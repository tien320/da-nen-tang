import '../../../core/network/api_client.dart';
import 'grocery_models.dart';

class GroceryRepository {
  const GroceryRepository({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  Future<FoodCatalog> getFoodCatalog() async {
    final data = await _api.getData('food/');
    return FoodCatalog.fromData(data);
  }

  // TODO(API): POST /food/ — confirm the food catalog write contract.
  Future<void> createFood({
    required String name,
    required String categoryId,
    required String unitId,
  }) async {
    await _api.postData(
      'food/',
      data: {'name': name, 'categoryId': categoryId, 'unitId': unitId},
    );
  }

  // TODO(API): PUT /food/{foodId}/ — confirm the food catalog update contract.
  Future<void> updateFood({
    required String foodId,
    required String name,
    required String categoryId,
    required String unitId,
  }) async {
    await _api.putData(
      'food/${Uri.encodeComponent(foodId)}/',
      data: {'name': name, 'categoryId': categoryId, 'unitId': unitId},
    );
  }

  // TODO(API): DELETE /food/{foodId}/ — confirm the food catalog delete contract.
  Future<void> deleteFood(String foodId) async {
    await _api.deleteData('food/${Uri.encodeComponent(foodId)}/');
  }

  Future<List<FridgeItem>> getFridgeItems() async {
    final data = await _api.getData('fridge/');
    return jsonRecords(
      data,
      keys: const ['fridge', 'fridgeItems', 'fridge_items', 'foods', 'items'],
    ).map(FridgeItem.fromJson).toList();
  }

  // TODO(API): GET /fridge/{fridgeId}/ — confirm detail response shape.
  Future<FridgeItem> getFridgeItem(String fridgeId) async {
    final data = await _api.getData(
      'fridge/${Uri.encodeComponent(fridgeId)}/',
    );
    return FridgeItem.fromJson(jsonMap(data));
  }

  // TODO(API): GET /fridge/{fridgeId}/history/ — confirm history fields.
  Future<List<Map<String, dynamic>>> getFridgeItemHistory(
    String fridgeId,
  ) async {
    return jsonRecords(
      await _api.getData(
        'fridge/${Uri.encodeComponent(fridgeId)}/history/',
      ),
      keys: const ['history', 'items'],
    );
  }

  Future<void> addFridgeItem({
    required String foodId,
    required String foodName,
    required String quantity,
    required String unit,
    required String expiryDate,
    required String storageLocation,
  }) async {
    await _api.postData(
      'fridge/',
      data: {
        'foodId': foodId,
        'foodName': foodName,
        'quantity': quantity,
        'unit': unit,
        'expiryDate': expiryDate,
        'storageLocation': storageLocation,
      },
    );
  }

  // TODO(API): PUT /fridge/{fridgeId}/ — confirm the fridge item update contract.
  Future<void> updateFridgeItem({
    required String fridgeId,
    required String foodId,
    required String foodName,
    required String quantity,
    required String unit,
    required String expiryDate,
    required String storageLocation,
  }) async {
    await _api.putData(
      'fridge/${Uri.encodeComponent(fridgeId)}/',
      data: {
        'foodId': foodId,
        'foodName': foodName,
        'quantity': quantity,
        'unit': unit,
        'expiryDate': expiryDate,
        'storageLocation': storageLocation,
      },
    );
  }

  // TODO(API): DELETE /fridge/{fridgeId}/ — confirm the fridge item delete contract.
  Future<void> deleteFridgeItem(String fridgeId) async {
    await _api.deleteData('fridge/${Uri.encodeComponent(fridgeId)}/');
  }

  Future<List<ShoppingList>> getShoppingLists() async {
    final data = await _api.getData('shopping/');
    return jsonRecords(
      data,
      keys: const ['lists', 'shoppingLists', 'shoppingList', 'items'],
    ).map(ShoppingList.fromJson).toList();
  }

  Future<String> createShoppingList({
    required String name,
    String assignedTo = '',
    String? date,
  }) async {
    final data = await _api.postData(
      'shopping/',
      data: {
        'name': name,
        'assignedTo': assignedTo,
        if (date != null) 'date': date,
      },
    );
    final payload = jsonMap(data);
    return (payload['listId'] ?? payload['id'] ?? '').toString();
  }

  // TODO(API): GET /shopping/{listId}/ — confirm list detail response shape.
  Future<ShoppingList> getShoppingList(String listId) async {
    final data = await _api.getData(
      'shopping/${Uri.encodeComponent(listId)}/',
    );
    return ShoppingList.fromJson(jsonMap(data));
  }

  // TODO(API): DELETE /shopping/{listId}/ — confirm the shopping list delete contract.
  Future<void> deleteShoppingList(String listId) async {
    await _api.deleteData('shopping/${Uri.encodeComponent(listId)}/');
  }

  Future<void> addShoppingTask({
    required String listId,
    required String foodName,
    required String quantity,
  }) async {
    await _api.postData(
      'shopping/task/',
      data: {
        'listId': _parseId(listId),
        'tasks': [
          {'foodName': foodName, 'quantity': quantity}
        ],
      },
    );
  }

  // TODO(API): PUT /shopping/task/{taskId}/ — confirm the purchased-state contract.
  Future<void> updateShoppingTask({
    required String taskId,
    required bool completed,
  }) async {
    await _api.putData(
      'shopping/task/${Uri.encodeComponent(taskId)}/',
      data: {'completed': completed},
    );
  }

  // TODO(API): DELETE /shopping/task/{taskId}/ — confirm task delete contract.
  Future<void> deleteShoppingTask(String taskId) async {
    await _api.deleteData(
      'shopping/task/${Uri.encodeComponent(taskId)}/',
    );
  }

  Future<List<MealPlan>> getMealPlans({
    String? startDate,
    String? endDate,
  }) async {
    final data = await _api.getData(
      'meal/',
      queryParameters: {
        if (startDate != null) 'startDate': startDate,
        if (endDate != null) 'endDate': endDate,
      },
    );
    return jsonRecords(data,
            keys: const ['meals', 'mealPlans', 'mealList', 'items'])
        .map(MealPlan.fromJson)
        .toList();
  }

  // TODO(API): PUT /meal/{mealId}/ — confirm the meal plan update contract.
  Future<void> updateMealPlan({
    required String mealId,
    required String title,
    required String date,
    required String mealType,
  }) async {
    await _api.putData(
      'meal/${Uri.encodeComponent(mealId)}/',
      data: {'mealName': title, 'date': date, 'mealType': mealType},
    );
  }

  // Keep the existing collection write route used by the current app.
  Future<void> createMealPlan({
    required String title,
    required String date,
    required String mealType,
  }) async {
    await _api.putData(
      'meal/',
      data: {'mealName': title, 'date': date, 'mealType': mealType},
    );
  }

  // TODO(API): DELETE /meal/{mealId}/ — confirm the meal plan delete contract.
  Future<void> deleteMealPlan(String mealId) async {
    await _api.deleteData('meal/${Uri.encodeComponent(mealId)}/');
  }

  Future<List<Recipe>> getRecipes() async {
    final data = await _api.getData('recipe/');
    return jsonRecords(data, keys: const ['recipes', 'recipeList', 'items'])
        .map(Recipe.fromJson)
        .toList();
  }

  // TODO(API): POST /recipe/ — agree on ingredient and instruction payloads.
  Future<void> createRecipe({
    required String name,
    required String description,
    required String duration,
    required List<Map<String, dynamic>> ingredients,
    required String instructions,
  }) async {
    await _api.postData(
      'recipe/',
      data: {
        'name': name,
        'description': description,
        'duration': duration,
        'ingredients': ingredients,
        'instructions': instructions,
      },
    );
  }

  // TODO(API): PUT /recipe/{recipeId}/ — agree on ingredient and instruction payloads.
  Future<void> updateRecipe({
    required String recipeId,
    required String name,
    required String description,
    required String duration,
    required List<Map<String, dynamic>> ingredients,
    required String instructions,
  }) async {
    await _api.putData(
      'recipe/${Uri.encodeComponent(recipeId)}/',
      data: {
        'name': name,
        'description': description,
        'duration': duration,
        'ingredients': ingredients,
        'instructions': instructions,
      },
    );
  }

  Future<void> deleteRecipe(String recipeId) async {
    await _api.deleteData(
      'recipe/',
      data: {'recipeId': _parseId(recipeId)},
    );
  }

  // TODO(API): PUT /recipe/{recipeId}/favorite/ — confirm favorite-state contract.
  Future<void> setRecipeFavorite({
    required String recipeId,
    required bool favorite,
  }) async {
    await _api.putData(
      'recipe/${Uri.encodeComponent(recipeId)}/favorite/',
      data: {'favorite': favorite},
    );
  }

  // TODO(API): GET /recipe/suggestions/ — confirm suggestion response fields.
  Future<List<Map<String, dynamic>>> getRecipeSuggestions() async {
    return jsonRecords(
      await _api.getData('recipe/suggestions/'),
      keys: const ['suggestions', 'recipes', 'items'],
    );
  }

  // TODO(API): POST /recipe/{recipeId}/meal/ — confirm schedule payload.
  Future<void> addRecipeToMealPlan({
    required String recipeId,
    required String date,
    required String mealType,
  }) async {
    await _api.postData(
      'recipe/${Uri.encodeComponent(recipeId)}/meal/',
      data: {'date': date, 'mealType': mealType},
    );
  }

  // TODO(API): POST /shopping/{listId}/recipe-items/ — confirm missing-item behavior.
  Future<void> addMissingRecipeItemsToShoppingList({
    required String listId,
    required String recipeId,
  }) async {
    await _api.postData(
      'shopping/${Uri.encodeComponent(listId)}/recipe-items/',
      data: {'recipeId': _parseId(recipeId)},
    );
  }

  // TODO(API): GET /statistics/ — confirm aggregate response fields.
  Future<Map<String, dynamic>> getStatistics({
    required String period,
    String? startDate,
    String? endDate,
  }) async {
    return jsonMap(
      await _api.getData(
        'statistics/',
        queryParameters: {
          'period': period,
          if (startDate != null) 'startDate': startDate,
          if (endDate != null) 'endDate': endDate,
        },
      ),
    );
  }

  Object _parseId(String id) => int.tryParse(id) ?? id;
}
