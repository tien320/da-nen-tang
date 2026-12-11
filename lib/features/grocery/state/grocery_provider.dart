import 'package:flutter/foundation.dart';

import '../../../core/errors/api_exception.dart';
import '../data/grocery_models.dart';
import '../data/grocery_repository.dart';

class GroceryProvider extends ChangeNotifier {
  GroceryProvider({required GroceryRepository repository})
      : _repository = repository;

  final GroceryRepository _repository;

  List<FoodItem> foods = const [];
  List<String> foodCategories = const [];
  List<String> foodUnits = const [];
  List<FridgeItem> fridgeItems = const [];
  List<ShoppingList> shoppingLists = const [];
  List<MealPlan> mealPlans = const [];
  List<Recipe> recipes = const [];

  bool loadingFoods = false;
  bool loadingFridge = false;
  bool loadingShopping = false;
  bool loadingMeals = false;
  bool loadingRecipes = false;
  bool addingFridgeItem = false;
  bool addingShoppingTask = false;
  bool creatingShoppingList = false;
  bool deletingShoppingList = false;
  bool updatingMeal = false;
  final Set<String> deletingRecipeIds = {};
  String? foodsError;
  String? fridgeError;
  String? shoppingError;
  String? mealsError;
  String? recipesError;

  Future<void> loadFoods() async {
    loadingFoods = true;
    foodsError = null;
    notifyListeners();
    try {
      final catalog = await _repository.getFoodCatalog();
      foods = catalog.foods;
      foodCategories = catalog.categories;
      foodUnits = catalog.units;
    } catch (error) {
      foodsError = _message(error);
    } finally {
      loadingFoods = false;
      notifyListeners();
    }
  }

  Future<void> loadFridge() async {
    loadingFridge = true;
    fridgeError = null;
    notifyListeners();
    try {
      fridgeItems = await _repository.getFridgeItems();
    } catch (error) {
      fridgeError = _message(error);
    } finally {
      loadingFridge = false;
      notifyListeners();
    }
  }

  Future<void> loadShopping() async {
    loadingShopping = true;
    shoppingError = null;
    notifyListeners();
    try {
      shoppingLists = await _repository.getShoppingLists();
    } catch (error) {
      shoppingError = _message(error);
    } finally {
      loadingShopping = false;
      notifyListeners();
    }
  }

  Future<void> loadMeals() async {
    loadingMeals = true;
    mealsError = null;
    notifyListeners();
    try {
      mealPlans = await _repository.getMealPlans();
    } catch (error) {
      mealsError = _message(error);
    } finally {
      loadingMeals = false;
      notifyListeners();
    }
  }

  Future<void> loadRecipes() async {
    loadingRecipes = true;
    recipesError = null;
    notifyListeners();
    try {
      recipes = await _repository.getRecipes();
    } catch (error) {
      recipesError = _message(error);
    } finally {
      loadingRecipes = false;
      notifyListeners();
    }
  }

  Future<void> loadAll() async {
    await Future.wait([
      loadFoods(),
      loadFridge(),
      loadShopping(),
      loadMeals(),
      loadRecipes(),
    ]);
  }

  Future<void> addFridgeItem({
    required String foodId,
    required String foodName,
    required String quantity,
    required String unit,
    required String expiryDate,
    required String storageLocation,
  }) async {
    addingFridgeItem = true;
    notifyListeners();
    try {
      await _repository.addFridgeItem(
        foodId: foodId,
        foodName: foodName,
        quantity: quantity,
        unit: unit,
        expiryDate: expiryDate,
        storageLocation: storageLocation,
      );
      await loadFridge();
    } finally {
      addingFridgeItem = false;
      notifyListeners();
    }
  }

  Future<void> createShoppingList({
    required String name,
    String assignedTo = '',
    String? date,
  }) async {
    if (creatingShoppingList) {
      throw const ApiException(message: 'Đang tạo danh sách, vui lòng đợi.');
    }
    creatingShoppingList = true;
    notifyListeners();
    try {
      await _repository.createShoppingList(
        name: name,
        assignedTo: assignedTo,
        date: date,
      );
      await loadShopping();
    } finally {
      creatingShoppingList = false;
      notifyListeners();
    }
  }

  Future<void> deleteShoppingList(String listId) async {
    if (deletingShoppingList) return;
    deletingShoppingList = true;
    notifyListeners();
    try {
      await _repository.deleteShoppingList(listId);
      await loadShopping();
    } finally {
      deletingShoppingList = false;
      notifyListeners();
    }
  }

  Future<void> addShoppingTask({
    required String listId,
    required String foodName,
    required String quantity,
  }) async {
    if (addingShoppingTask) {
      throw const ApiException(
        message: 'Mặt hàng đang được thêm, vui lòng đợi.',
      );
    }
    addingShoppingTask = true;
    notifyListeners();
    try {
      await _repository.addShoppingTask(
        listId: listId,
        foodName: foodName,
        quantity: quantity,
      );
      await loadShopping();
    } finally {
      addingShoppingTask = false;
      notifyListeners();
    }
  }

  Future<void> createMealPlan({
    required String title,
    required String date,
    required String mealType,
  }) async {
    updatingMeal = true;
    notifyListeners();
    try {
      await _repository.createMealPlan(
        title: title,
        date: date,
        mealType: mealType,
      );
      await loadMeals();
    } finally {
      updatingMeal = false;
      notifyListeners();
    }
  }

  Future<void> deleteMealPlan(String mealId) async {
    await _repository.deleteMealPlan(mealId);
    await loadMeals();
  }

  Future<void> updateMealPlan({
    required String mealId,
    required String title,
    required String date,
    required String mealType,
  }) async {
    if (updatingMeal) return;
    updatingMeal = true;
    notifyListeners();
    try {
      await _repository.updateMealPlan(
        mealId: mealId,
        title: title,
        date: date,
        mealType: mealType,
      );
      await loadMeals();
    } finally {
      updatingMeal = false;
      notifyListeners();
    }
  }

  Future<void> deleteRecipe(String recipeId) async {
    if (deletingRecipeIds.contains(recipeId)) {
      throw const ApiException(message: 'Công thức đang được xóa.');
    }
    deletingRecipeIds.add(recipeId);
    notifyListeners();
    try {
      await _repository.deleteRecipe(recipeId);
      await loadRecipes();
    } finally {
      deletingRecipeIds.remove(recipeId);
      notifyListeners();
    }
  }

  String _message(Object error) {
    if (error is ApiException) return error.message;
    return 'Đã xảy ra lỗi: $error';
  }
}
