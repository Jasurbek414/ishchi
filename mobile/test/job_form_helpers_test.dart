import 'package:flutter_test/flutter_test.dart';
import 'package:ishchi/widgets/job_form/job_form_common.dart';

void main() {
  test('formatDigitsWithSpaces and parseFormattedAmount handle money cleanly', () {
    expect(formatDigitsWithSpaces('4000000'), '4 000 000');
    expect(formatDigitsWithSpaces('250000'), '250 000');
    expect(formatDigitsWithSpaces('500'), '500');

    expect(parseFormattedAmount('4 000 000'), 4000000);
    expect(parseFormattedAmount('4,000,000'), 4000000);
    expect(parseFormattedAmount('0'), 0);
    expect(parseFormattedAmount('   '), isNull);
    expect(parseFormattedAmount('abc'), isNull);
  });

  test('ThousandsSeparatorInputFormatter strips non-digits and groups thousands', () {
    final formatter = ThousandsSeparatorInputFormatter();
    final res = formatter.formatEditUpdate(
      const TextEditingValue(text: ''),
      const TextEditingValue(text: '2500000som'),
    );
    expect(res.text, '2 500 000');
    expect(res.selection.baseOffset, res.text.length);
  });
}
