// lib/auth/signup_screen.dart
import 'package:flutter/gestures.dart'; // For TapGestureRecognizer
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart'; // For Provider.of
import '../theme/app_theme.dart'; // For AuthUiColors
import 'auth_header.dart'; // For the reusable AuthHeader
import '../services/firebase_service.dart'; // For FirebaseService methods
import 'package:firebase_auth/firebase_auth.dart'; // For FirebaseAuthException

class SignupScreen extends StatefulWidget {
  const SignupScreen({Key? key}) : super(key: key);

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  // --- State Variables and Controllers ---
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();

  bool _showPassword = false;
  bool _showConfirmPassword = false;
  bool _isLoading = false;
  bool _acceptTerms = false;

  // --- Handlers ---
  void _handleSignup() async {
    final String name = _nameController.text.trim();
    final String email = _emailController.text.trim();
    final String password = _passwordController.text.trim();
    final String confirmPassword = _confirmPasswordController.text.trim();

    // Basic input validation
    if (name.isEmpty || email.isEmpty || password.isEmpty || confirmPassword.isEmpty) { // Corrected isEmpty usage
      _showAlertDialog('Error', 'Please fill in all fields');
      return;
    }

    if (password != confirmPassword) {
      _showAlertDialog('Error', 'Passwords do not match');
      return;
    }

    if (password.length < 6) {
      _showAlertDialog('Error', 'Password must be at least 6 characters long');
      return;
    }

    if (!_acceptTerms) {
      _showAlertDialog('Error', 'Please accept the terms and conditions');
      return;
    }

    setState(() {
      _isLoading = true; // Show loading indicator
    });

    try {
      // Access FirebaseService from the provider tree
      final firebaseService = Provider.of<FirebaseService>(context, listen: false);
      await firebaseService.signUpWithEmail(email, password); // Call Firebase signup

      if (mounted) { // Check if the widget is still in the tree before async callback
        _showAlertDialog('Success', 'Account created successfully! Please check your email to verify.', () {
          // On success, navigate to the main app home screen, replacing the current route
          Navigator.of(context).pushReplacementNamed('/home');
        });
      }
    } on FirebaseAuthException catch (e) {
      // Handle specific Firebase Authentication errors
      String errorMessage = 'An unknown error occurred.';
      if (e.code == 'weak-password') {
        errorMessage = 'The password provided is too weak.';
      } else if (e.code == 'email-already-in-use') {
        errorMessage = 'An account already exists for that email.';
      } else if (e.code == 'invalid-email') {
        errorMessage = 'The email address is not valid.';
      } else {
        errorMessage = e.message ?? errorMessage; // Use Firebase message if available
      }
      _showAlertDialog('Signup Failed', errorMessage);
    } catch (e) {
      // Catch any other unexpected errors
      _showAlertDialog('Error', 'Failed to create account: $e');
    } finally {
      setState(() {
        _isLoading = false; // Hide loading indicator
      });
    }
  }

  // Helper method to show an AlertDialog
  void _showAlertDialog(String title, String message, [VoidCallback? onPressed]) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: <Widget>[
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(); // Dismiss the dialog
                onPressed?.call(); // Execute optional callback
              },
              child: const Text('OK'),
            ),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose(); // Always call super.dispose()
  }

  @override
  Widget build(BuildContext context) {
    // Define consistent heights for header and overlap
        const double headerHeight = 320.0; // Increased height to prevent overflow
    const double overlapHeight = 20.0;

    return Scaffold(
      backgroundColor: AuthUiColors.white, // Using AppColors.white (or your desired scaffold background)
      body: Stack( // Use Stack for layering widgets (header and overlapping form)
        children: [
          // 1. AuthHeader: The background hero section at the top
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: headerHeight, // Fixed height for the header area
            child: AuthHeader(
              title: 'Create Account',
              subtitle: 'Join us to start monitoring air quality',
              logoIcon: FontAwesomeIcons.wind,
              onBackPress: () {
                // Pop back to the previous screen (likely LoginScreen or LandingScreen)
                Navigator.of(context).pop();
              },
            ),
          ), // <--- COMMA IS CRUCIAL HERE

          // 2. Form Container: The white rounded form that overlaps the header
          Positioned(
            // This positions the top of the form container.
            // (headerHeight - overlapHeight) makes it start `overlapHeight` pixels
            // before the header ends, creating the overlap effect.
            top: headerHeight - overlapHeight,
            left: 0,
            right: 0,
            bottom: 0, // Allows the container to expand to the bottom of the screen
            child: Container(
              decoration: const BoxDecoration(
                color: AuthUiColors.white, // Form background color
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(24),
                  topRight: Radius.circular(24),
                ),
              ),
              // Wrap content in SingleChildScrollView to prevent overflow when keyboard appears
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch, // Make children fill horizontal space
                  children: [
                    const Text(
                      'Sign Up',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: AuthUiColors.textDark, // Form title color
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 32), // Spacing below title

                    // Full Name Input
                    _buildInputField(
                      label: 'Full Name',
                      controller: _nameController,
                      hintText: 'Enter your full name',
                      icon: Icons.person_outline,
                      autoCapitalize: TextCapitalization.words,
                    ),

                    // Email Address Input
                    _buildInputField(
                      label: 'Email Address',
                      controller: _emailController,
                      hintText: 'Enter your email',
                      icon: Icons.mail_outline,
                      keyboardType: TextInputType.emailAddress,
                      autoCapitalize: TextCapitalization.none,
                    ),

                    // Password Input
                    _buildPasswordField(
                      label: 'Password',
                      controller: _passwordController,
                      hintText: 'Create a password',
                      showPassword: _showPassword,
                      onToggle: () {
                        setState(() { // setState updates the UI
                          _showPassword = !_showPassword;
                        });
                      },
                    ),

                    // Confirm Password Input
                    _buildPasswordField(
                      label: 'Confirm Password',
                      controller: _confirmPasswordController,
                      hintText: 'Confirm your password',
                      showPassword: _showConfirmPassword,
                      onToggle: () {
                        setState(() { // setState updates the UI
                          _showConfirmPassword = !_showConfirmPassword;
                        });
                      },
                    ),

                    // Terms and Conditions Checkbox
                    GestureDetector( // Allows tapping on the entire row to toggle checkbox
                      onTap: () {
                        setState(() { // setState updates the UI
                          _acceptTerms = !_acceptTerms;
                        });
                      },
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 32),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start, // Aligns checkbox and text at the top
                          children: [
                            Container(
                              width: 20,
                              height: 20,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(
                                  color: _acceptTerms ? AuthUiColors.primaryGreen : AuthUiColors.borderGrey,
                                  width: 2,
                                ),
                                color: _acceptTerms ? AuthUiColors.primaryGreen : Colors.transparent,
                              ),
                              alignment: Alignment.center,
                              child: _acceptTerms
                                  ? const Icon(Icons.check, size: 14, color: AuthUiColors.white)
                                  : null,
                            ),
                            const SizedBox(width: 12),
                            Expanded( // Ensures text wraps if it's too long
                              child: RichText( // Used for mixed styling (links within text)
                                text: TextSpan(
                                  text: 'I agree to the ',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: AuthUiColors.textGrey, // Link text grey
                                    height: 1.4,
                                  ),
                                  children: [
                                    TextSpan(
                                      text: 'Terms of Service',
                                      style: const TextStyle(
                                        color: AuthUiColors.primaryGreen, // Link color
                                        fontWeight: FontWeight.w600,
                                      ),
                                      recognizer: TapGestureRecognizer()..onTap = () {
                                        _showAlertDialog('Terms of Service', 'Placeholder for Terms of Service content.');
                                      },
                                    ),
                                    const TextSpan(text: ' and '),
                                    TextSpan(
                                      text: 'Privacy Policy',
                                      style: const TextStyle(
                                        color: AuthUiColors.primaryGreen, // Link color
                                        fontWeight: FontWeight.w600,
                                      ),
                                      recognizer: TapGestureRecognizer()..onTap = () {
                                        _showAlertDialog('Privacy Policy', 'Placeholder for Privacy Policy content.');
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Create Account Button
                    ElevatedButton(
                      onPressed: _isLoading ? null : _handleSignup, // Disable if loading
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AuthUiColors.primaryGreen, // Button background
                        foregroundColor: AuthUiColors.white, // Button text color
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 2,
                        shadowColor: Colors.black.withOpacity(0.1),
                      ),
                      child: Text(
                        _isLoading ? 'Creating Account...' : 'Create Account',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Removed Divider (OR) and Google Button as requested
                    // _buildDivider(), // This line is now gone from here
                    // const SizedBox(height: 24), // This line is now gone from here
                    // OutlinedButton(...) // This button is now gone from here
                    // const SizedBox(height: 32), // This line is now gone from here

                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text(
                          "Already have an account? ",
                          style: TextStyle(
                            fontSize: 14,
                            color: AuthUiColors.textGrey, // Prompt text color
                          ),
                        ),
                        GestureDetector(
                          onTap: () {
                            Navigator.of(context).pushReplacementNamed('/login'); // Navigate to login, replacing current route
                          },
                          child: const Text(
                            'Sign in here', // Link text color
                            style: TextStyle(
                              fontSize: 14,
                              color: AuthUiColors.primaryGreen,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ), // <--- This closes the second Positioned widget
          ), // <--- This closes the children list of Stack
        ], // <--- This closes the Stack widget
      ), // <--- This closes the Scaffold widget
    ); // <--- This is the final closing parenthesis for the build method's return statement.
  }

  // --- Helper Methods for Input Fields (Custom styled to match RN design) ---
  // These methods are now correctly placed INSIDE the _SignupScreenState class.
  Widget _buildInputField({
    required String label,
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    TextCapitalization autoCapitalize = TextCapitalization.sentences,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AuthUiColors.textDark, // Label text color
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: AuthUiColors.backgroundLightGrey, // Input field background color
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AuthUiColors.borderGrey, width: 1), // Input field border color
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Icon(icon, size: 20, color: AuthUiColors.textGrey), // Icon color
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: controller,
                    keyboardType: keyboardType,
                    textCapitalization: autoCapitalize,
                    decoration: InputDecoration(
                      hintText: hintText,
                      hintStyle: const TextStyle(color: AuthUiColors.textGrey), // Hint text color
                      border: InputBorder.none, // Remove default TextField border
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    style: const TextStyle(
                      color: AuthUiColors.textDark, // User-typed text color (dark for visibility)
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPasswordField({
    required String label,
    required TextEditingController controller,
    required String hintText,
    required bool showPassword,
    required VoidCallback onToggle,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AuthUiColors.textDark, // Label text color
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: AuthUiColors.backgroundLightGrey, // Input field background color
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AuthUiColors.borderGrey, width: 1), // Input field border color
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                const Icon(Icons.lock_outline, size: 20, color: AuthUiColors.textGrey), // Icon color
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: controller,
                    obscureText: !showPassword,
                    decoration: InputDecoration(
                      hintText: hintText,
                      hintStyle: const TextStyle(color: AuthUiColors.textGrey), // Hint text color
                      border: InputBorder.none, // Remove default TextField border
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    style: const TextStyle(
                      color: AuthUiColors.textDark, // User-typed text color (dark for visibility)
                      fontSize: 16,
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: onToggle,
                  child: Padding(
                    padding: const EdgeInsets.all(4.0),
                    child: Icon(
                      showPassword ? Icons.visibility_off : Icons.visibility,
                      size: 20,
                      color: AuthUiColors.textGrey, // Suffix icon color
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Helper method for the divider (can remain, but its call site is removed)
  Widget _buildDivider() {
    return const Row(
      children: [
        Expanded(
          child: Divider(
            height: 1,
            color: AuthUiColors.borderGrey,
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'or',
            style: TextStyle(
              fontSize: 14,
              color: AuthUiColors.textGrey,
            ),
          ),
        ),
        Expanded(
          child: Divider(
            height: 1,
            color: AuthUiColors.borderGrey,
          ),
        ),
      ],
    );
  }
}