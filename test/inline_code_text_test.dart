import 'package:agent_forge/core/widgets/inline_code_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('splits backtick segments into code spans', () {
    expect(InlineCodeText.segments('after `print("debug")`. Why?'), [
      ('after ', false),
      ('print("debug")', true),
      ('. Why?', false),
    ]);
  });

  test('plain text is one segment', () {
    expect(InlineCodeText.segments('no code here'), [('no code here', false)]);
  });

  test('an unmatched backtick stays literal', () {
    expect(InlineCodeText.segments('a `b` c `d'), [('a ', false), ('b', true), (' c `d', false)]);
  });
}
