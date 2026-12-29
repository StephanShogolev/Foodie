import 'package:foodie_core/foodie_core.dart';
import 'package:flutter/foundation.dart';

class Basket extends ChangeNotifier {
  final List<BasketLine> lines = [];
  Venue? venue;
  int utensils = 0;
  int get quantity => lines.fold(0, (total, line) => total + line.quantity);
  int get subtotal =>
      lines.fold(0, (total, line) => total + line.quantity * line.dish.price);
  int get fee => venue?.fee ?? 0;
  int get total => subtotal + fee;
  bool get empty => lines.isEmpty;
  void add(Venue restaurant, Dish dish, int count, Set<String> removed) {
    if (count < 1 || count > 20) {
      throw RangeError.range(count, 1, 20, 'count');
    }
    if (venue?.id != restaurant.id) clear();
    venue = restaurant;
    final sorted = removed.toList()..sort();
    final index = lines.indexWhere(
      (line) => line.dish.id == dish.id && listEquals(line.removed, sorted),
    );
    if (index < 0) {
      if (lines.length >= 30) {
        throw StateError('The cart supports up to 30 different dishes.');
      }
      lines.add(BasketLine(dish, count, sorted));
    } else {
      final next = lines[index].quantity + count;
      if (next > 20) throw StateError('The limit is 20 per dish.');
      lines[index].quantity = next;
    }
    notifyListeners();
  }

  void change(BasketLine line, int count) {
    if (count < 1) {
      lines.remove(line);
      if (lines.isEmpty) {
        clear();
        return;
      }
    } else if (count <= 20) {
      line.quantity = count;
    }
    notifyListeners();
  }

  void changeUtensils(int count) {
    utensils = count.clamp(0, 20);
    notifyListeners();
  }

  void clear() {
    lines.clear();
    utensils = 0;
    venue = null;
    notifyListeners();
  }
}

class BasketLine {
  BasketLine(this.dish, this.quantity, this.removed);
  final Dish dish;
  int quantity;
  final List<String> removed;
  CheckoutLine toCheckoutLine() => CheckoutLine(
    menuItemId: dish.id,
    quantity: quantity,
    removedIngredients: removed,
  );
}
