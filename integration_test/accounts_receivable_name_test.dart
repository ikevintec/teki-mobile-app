import 'package:integration_test/integration_test.dart';
import '../test/widgets/accounts_receivable_name_test.dart' as checks;

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  checks.runAccountsReceivableNameTests(
    native: true,
    capture: (name) async {
      await binding.takeScreenshot('cuentas-$name');
    },
  );
}
