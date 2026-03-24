// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:linkedout_v2/main.dart';

void main() {
  testWidgets('Sign up, login and see profile reflect account',
      (WidgetTester tester) async {
    await tester.pumpWidget(const LinkedOutApp());
    await tester.pumpAndSettle();

    // should start on login page
    expect(find.text('Login'), findsOneWidget);

    // navigate to sign up
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    // try invalid email first
    await tester.enterText(find.byType(TextFormField).at(0), 'Test User');
    await tester.enterText(find.byType(TextFormField).at(1), 'testexample.com');
    await tester.enterText(find.byType(TextFormField).at(2), 'Aa1!abcd');
    await tester.enterText(find.byType(TextFormField).at(3), 'Aa1!abcd');
    await tester.tap(find.text('Sign Up'));
    await tester.pump();
    expect(find.text('Enter a valid email'), findsOneWidget);

    // fix email but use weak password
    await tester.enterText(
        find.byType(TextFormField).at(1), 'test@example.com');
    await tester.enterText(find.byType(TextFormField).at(2), 'weakpass');
    await tester.enterText(find.byType(TextFormField).at(3), 'weakpass');
    await tester.tap(find.text('Sign Up'));
    await tester.pump();
    // error message should mention missing requirements
    expect(find.byWidgetPredicate((w) {
      return w is Text &&
          (w.data!.contains('Add at least') ||
              w.data!.contains('Password must be'));
    }), findsOneWidget);

    // now provide correct values
    await tester.enterText(find.byType(TextFormField).at(2), 'Aa1!abcd');
    await tester.enterText(find.byType(TextFormField).at(3), 'Aa1!abcd');
    await tester.pump();
    // error message should disappear (no 'Add at least' or 'Password must be')
    expect(find.byWidgetPredicate((w) {
      return w is Text &&
          (w.data!.contains('Add at least') ||
              w.data!.contains('Password must be'));
    }), findsNothing);
    // also try toggling visibility icon
    await tester.tap(find.byIcon(Icons.visibility_off).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.visibility).first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sign Up'));
    await tester.pumpAndSettle();

    // should go directly to the home feed after signing up
    expect(find.text('LinkedOut'), findsOneWidget);

    // open drawer and go to profile
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('PROFILE'));
    await tester.pumpAndSettle();

    // profile name should match the one signed up
    expect(find.text('Test User'), findsOneWidget);
  });

  testWidgets('App renders and shows comments/story',
      (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const LinkedOutApp());
    await tester.pumpAndSettle();

    // Verify that the app renders by checking the title in the AppBar.
    expect(find.text('LinkedOut'), findsOneWidget);

    // Add a comment to the first post.
    await tester.tap(find.byIcon(Icons.comment_outlined).first);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'Nice post!');
    await tester.tap(find.text('Post'));
    await tester.pumpAndSettle();

    expect(find.text('Nice post!'), findsOneWidget);

    // Create a story via FAB dialog
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Hello story');
    await tester.tap(find.text('Add as Story'));
    await tester.pumpAndSettle();

    // New story should appear in the story bar with avatar label 'You'
    expect(find.text('You'), findsWidgets);

    // Navigate to profile via drawer
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('PROFILE'));
    await tester.pumpAndSettle();

    // Profile header should show open to work badge
    expect(find.text('Open to Work'), findsOneWidget);
  });
}
