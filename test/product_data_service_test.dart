
import 'package:flutter_test/flutter_test.dart';

import 'package:skinai_app/services/product_data_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final productService = ProductDataService();

  test('Loads all facial products from expanded Watsons catalogue', () async {
    final products = await productService.loadProducts();

    expect(products, isNotEmpty);
    expect(products.length, greaterThanOrEqualTo(300));
    expect(products.every((product) => product.isFacialProduct), isTrue);
    expect(
      products.any((product) => product.imageUrl.startsWith('https://')),
      isTrue,
    );
  });

  test('Can include non-facial products when requested', () async {
    final facial = await productService.loadProducts();
    final all = await productService.loadProducts(
      includeNonFacial: true,
    );

    expect(all.length, greaterThan(facial.length));
  });
}
