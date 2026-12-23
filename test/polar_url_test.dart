import 'package:eventhub_app/features/payments/polar_gateway.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only accepts a Polar Sandbox checkout URL', () {
    expect(
      isPolarSandboxCheckout(
        Uri.parse('https://sandbox.polar.sh/checkout/test'),
      ),
      isTrue,
    );
    expect(
      isPolarSandboxCheckout(Uri.parse('https://polar.sh/checkout/test')),
      isFalse,
    );
    expect(
      isPolarSandboxCheckout(
        Uri.parse('https://sandbox.polar.sh.evil.test/checkout/test'),
      ),
      isFalse,
    );
    expect(
      isPolarSandboxCheckout(
        Uri.parse('http://sandbox.polar.sh/checkout/test'),
      ),
      isFalse,
    );
    expect(
      isPolarSandboxCheckout(Uri.parse('https://sandbox.polar.sh/other')),
      isFalse,
    );
  });
}
