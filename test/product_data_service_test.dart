
import 'package:flutter_test/flutter_test.dart';

import 'package:skinai_app/services/product_data_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final productService = ProductDataService();

  test('Loads all facial products from Watsons catalogue', () async {
    final products = await productService.loadProducts();

    expect(products, isNotEmpty);
    expect(products.length, 31);
    expect(products.every((product) => product.isFacialProduct), isTrue);
  });

  test('Can include the non-facial product when requested', () async {
    final products = await productService.loadProducts(
      includeNonFacial: true,
    );

    expect(products.length, 32);
  });
}
