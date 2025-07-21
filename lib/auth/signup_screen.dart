import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';
import '../theme/app_theme.dart';
import 'auth_header.dart';
import '../services/firebase_service.dart';
import 'package:firebase_auth/firebase_auth.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({Key? key}) : super(key: key);

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();

  bool _showPassword = false;
  bool _showConfirmPassword = false;
  bool _isLoading = false;
  bool _acceptTerms = false;

  void _handleSignup() async {
    final String name = _nameController.text.trim();
    final String email = _emailController.text.trim();
    final String password = _passwordController.text.trim();
    final String confirmPassword = _confirmPasswordController.text.trim();

    if (name.isEmpty || email.isEmpty || password.isEmpty || confirmPassword.isEmpty) {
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
      _isLoading = true;
    });

    try {
      final firebaseService = Provider.of<FirebaseService>(context, listen: false);
      await firebaseService.signUpWithEmail(email, password);

      if (mounted) {
        _showAlertDialog('Success', 'Account created successfully! Please check your email to verify.', () {
          // FIX: Clear entire navigation stack and go to home
          Navigator.of(context).pushNamedAndRemoveUntil('/home', (route) => false);
        });
      }
    } on FirebaseAuthException catch (e) {
      String errorMessage = 'An unknown error occurred.';
      if (e.code == 'weak-password') {
        errorMessage = 'The password provided is too weak.';
      } else if (e.code == 'email-already-in-use') {
        errorMessage = 'An account already exists for that email.';
      } else if (e.code == 'invalid-email') {
        errorMessage = 'The email address is not valid.';
      } else {
        errorMessage = e.message ?? errorMessage;
      }
      _showAlertDialog('Signup Failed', errorMessage);
    } catch (e) {
      _showAlertDialog('Error', 'Failed to create account: $e');
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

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
                Navigator.of(context).pop();
                onPressed?.call();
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const double headerHeight = 320.0;
    const double overlapHeight = 20.0;

    return Scaffold(
      backgroundColor: AuthUiColors.white,
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: headerHeight,
            child: AuthHeader(
              title: 'Create Account',
              subtitle: 'Join us to start monitoring air quality',
              logoIcon: FontAwesomeIcons.wind,
              onBackPress: () {
                Navigator.of(context).pop();
              },
            ),
          ),
          Positioned(
            top: headerHeight - overlapHeight,
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              decoration: const BoxDecoration(
                color: AuthUiColors.white,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(24),
                  topRight: Radius.circular(24),
                ),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Sign Up',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: AuthUiColors.textDark,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 32),
                    _buildInputField(
                      label: 'Full Name',
                      controller: _nameController,
                      hintText: 'Enter your full name',
                      icon: Icons.person_outline,
                      autoCapitalize: TextCapitalization.words,
                    ),
                    _buildInputField(
                      label: 'Email Address',
                      controller: _emailController,
                      hintText: 'Enter your email',
                      icon: Icons.mail_outline,
                      keyboardType: TextInputType.emailAddress,
                      autoCapitalize: TextCapitalization.none,
                    ),
                    _buildPasswordField(
                      label: 'Password',
                      controller: _passwordController,
                      hintText: 'Create a password',
                      showPassword: _showPassword,
                      onToggle: () {
                        setState(() {
                          _showPassword = !_showPassword;
                        });
                      },
                    ),
                    _buildPasswordField(
                      label: 'Confirm Password',
                      controller: _confirmPasswordController,
                      hintText: 'Confirm your password',
                      showPassword: _showConfirmPassword,
                      onToggle: () {
                        setState(() {
                          _showConfirmPassword = !_showConfirmPassword;
                        });
                      },
                    ),
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          _acceptTerms = !_acceptTerms;
                        });
                      },
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 32),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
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
                            Expanded(
                              child: RichText(
                                text: TextSpan(
                                  text: 'I agree to the ',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: AuthUiColors.textGrey,
                                    height: 1.4,
                                  ),
                                  children: [
                                    TextSpan(
                                      text: 'Terms of Service',
                                      style: const TextStyle(
                                        color: AuthUiColors.primaryGreen,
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
                                        color: AuthUiColors.primaryGreen,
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

                    ElevatedButton(
                      onPressed: _isLoading ? null : _handleSignup,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AuthUiColors.primaryGreen,
                        foregroundColor: AuthUiColors.white,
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
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text(
                          "Already have an account? ",
                          style: TextStyle(
                            fontSize: 14,
                            color: AuthUiColors.textGrey,
                          ),
                        ),
                        GestureDetector(
                          onTap: () {
                            Navigator.of(context).pushReplacementNamed('/login');
                          },
                          child: const Text(
                            'Sign in here',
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
            ),
          ),
        ],
      ),
    );
  }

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
              color: AuthUiColors.textDark,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: AuthUiColors.backgroundLightGrey,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AuthUiColors.borderGrey, width: 1),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Icon(icon, size: 20, color: AuthUiColors.textGrey),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: controller,
                    keyboardType: keyboardType,
                    textCapitalization: autoCapitalize,
                    decoration: InputDecoration(
                      hintText: hintText,
                      hintStyle: const TextStyle(color: AuthUiColors.textGrey),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    style: const TextStyle(
                      color: AuthUiColors.textDark,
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
              color: AuthUiColors.textDark,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: AuthUiColors.backgroundLightGrey,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AuthUiColors.borderGrey, width: 1),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                const Icon(Icons.lock_outline, size: 20, color: AuthUiColors.textGrey),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: controller,
                    obscureText: !showPassword,
                    decoration: InputDecoration(
                      hintText: hintText,
                      hintStyle: const TextStyle(color: AuthUiColors.textGrey),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    style: const TextStyle(
                      color: AuthUiColors.textDark,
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
                      color: AuthUiColors.textGrey,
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