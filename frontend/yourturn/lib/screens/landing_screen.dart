import 'package:flutter/material.dart';
import 'package:yourturn/widgets/responsive_layout.dart'; 
import 'package:yourturn/utils/app_colors.dart';

// 1. Константы Цветов (Имитация Tailwind)
const Color gray900 = Color(0xFF1F2937);
const Color gray600 = Color(0xFF4B5563);
const Color gray100 = Color(0xFFF3F4F6);

class LandingScreen extends StatelessWidget {
  const LandingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final bool isMobile = ResponsiveLayout.isMobile(context);
    final double horizontalPadding = isMobile ? 24.0 : 48.0;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white, 
              Color(0xFFFDF2F8), 
              Color(0xFFFFF7ED), 
            ],
          ),
        ),
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _buildNavigationBar(context, horizontalPadding)),
            SliverToBoxAdapter(
              child: Center(
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 1280),
                  padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
                  child: Column(
                    children: [
                      _buildHeroSection(context),
                      _buildWhyChooseSection(context),
                      _buildFinalCtaSection(context),
                      _buildFooterSection(),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildHeroSection(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 64.0),
      child: ResponsiveLayout(
        mobile: Column(
          children: [
            _buildHeroText(context),
            const SizedBox(height: 32),
            _buildHeroImage(),
          ],
        ),
        tablet: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _buildHeroText(context)),
            const SizedBox(width: 48),
            Expanded(child: _buildHeroImage()),
          ],
        ),
        desktop: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _buildHeroText(context)),
            const SizedBox(width: 48),
            Expanded(child: _buildHeroImage()),
          ],
        ),
      ),
    );
  }
  
  Widget _buildWhyChooseSection(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 80.0),
      child: Column(
        children: [
          const Text(
            'Why Choose YourTurn?',
            style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: gray900),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 48),
          
          LayoutBuilder(
            builder: (context, constraints) {
              int crossAxisCount;
              double childAspectRatio;

              if (constraints.maxWidth > 900) { 
                crossAxisCount = 3; 
                childAspectRatio = 1.2; 
              } else if (constraints.maxWidth > 550) {
                crossAxisCount = 2; 
                childAspectRatio = 1.0; 
              } else {
                crossAxisCount = 1; 
                childAspectRatio = 2.0;
              }

              return GridView.count(
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: 32.0, 
                mainAxisSpacing: 32.0, 
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: childAspectRatio,
                children: [
                  _buildFeatureCard(context, Icons.compare_arrows, 'Smart Matching', 'Advanced filters help you find people who match your preferences and values.', primaryColor),
                  _buildFeatureCard(context, Icons.star, 'Premium Experience', 'Enjoy an ad-free, seamless dating experience designed for real connections.', secondaryColor),
                  _buildFeatureCard(context, Icons.security, 'Your Safety Matters', 'Verified profiles and safety features ensure a secure dating environment.', primaryColor),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildFinalCtaSection(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 80.0),
      child: Column(
        children: [
          const Text(
            'Ready to Find Someone Special?',
            style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: gray900),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 40), 
          _buildCtaButton(
            'Create Your Profile Now',
            primaryColor,
            secondaryColor,
            () => Navigator.pushNamed(context, '/register'),
            minWidth: 250, 
            minHeight: 56, 
          ),
        ],
      ),
    );
  }

  Widget _buildNavigationBar(BuildContext context, double horizontalPadding) {
    return Container(
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: gray100))),
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 16.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              const Icon(Icons.favorite, color: primaryColor, size: 32.0),
              const SizedBox(width: 8),
              _buildGradientText('YourTurn', const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            ],
          ),
          
          ResponsiveLayout.isMobile(context) 
            ? IconButton(icon: const Icon(Icons.menu), onPressed: () {})
            : Row(
                children: [
                  TextButton(
                    onPressed: () => Navigator.pushNamed(context, '/login'),
                    style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8)),
                    child: const Text('Sign In', style: TextStyle(color: primaryColor, fontWeight: FontWeight.w600)),
                  ),
                  const SizedBox(width: 16),
                  ElevatedButton(
                    onPressed: () => Navigator.pushNamed(context, '/register'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.0)),
                    ),
                    child: const Text('Join Now', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                  ),
                ],
              )
        ],
      ),
    );
  }

  Widget _buildHeroText(BuildContext context) { 
    final isMobile = ResponsiveLayout.isMobile(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            text: 'Find Your ',
            style: TextStyle(fontSize: 48, fontWeight: FontWeight.bold, color: gray900, height: 1.2),
            children: [
              WidgetSpan(
                child: _buildGradientText('Perfect Match', TextStyle(fontSize: 48, fontWeight: FontWeight.bold, height: 1.2)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'YourTurn is the modern dating app that helps you discover genuine connections. Get to know people who share your values, interests, and life goals.',
          style: TextStyle(fontSize: 18, color: gray600, height: 1.5),
        ),
        const SizedBox(height: 32),
        
        isMobile
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildCtaButton(
                    'Start Matching Today', primaryColor, secondaryColor, 
                    () => Navigator.pushNamed(context, '/register'), 
                    minWidth: double.infinity, 
                  ),
                  const SizedBox(height: 16),
                  _buildOutlineButton(
                    'Already Have an Account?', primaryColor, 
                    () => Navigator.pushNamed(context, '/login'),
                    isFullWidth: true, 
                  ),
                ],
              )
            : Row(
                children: [
                  Expanded( 
                    child: _buildCtaButton(
                      'Start Matching Today', primaryColor, secondaryColor, 
                      () => Navigator.pushNamed(context, '/register'), 
                      minWidth: 0, // Передаем 0, чтобы CtaButton знал, что Expanded контролирует ширину
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded( 
                    child: _buildOutlineButton(
                      'Already Have an Account?', primaryColor, 
                      () => Navigator.pushNamed(context, '/login'),
                      isFullWidth: true, 
                    ),
                  ),
                ],
              ),
      ],
    );
  }

  Widget _buildHeroImage() {
    return Container(
      height: 384, width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.favorite, size: 96, color: primaryColor.withOpacity(0.3)),
            const SizedBox(height: 8),
            const Text('Discover Real Connections', style: TextStyle(color: gray600)),
          ],
        ),
      ),
    );
  }

  Widget _buildFooterSection() {
    return Container(
      margin: const EdgeInsets.only(top: 80),
      padding: const EdgeInsets.symmetric(vertical: 32.0),
      decoration: const BoxDecoration(border: Border(top: BorderSide(color: gray100))),
      child: const Center(
        child: Text(
          '© 2025 YourTurn. All rights reserved. | Privacy Policy | Terms of Service',
          style: TextStyle(color: gray600),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
  
  Widget _buildGradientText(String text, TextStyle style) {
    return ShaderMask(
      shaderCallback: (bounds) => LinearGradient(
        colors: [primaryColor, secondaryColor],
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      ).createShader(bounds),
      child: Text(text, style: style.copyWith(color: Colors.white)),
    );
  }

  // МЕТОД КРИТИЧЕСКИ ИЗМЕНЕН
  Widget _buildCtaButton(String text, Color startColor, Color endColor, VoidCallback onPressed, {double minWidth = 150, double minHeight = 48}) {
    // ВНИМАНИЕ: Если minWidth установлен в 0, мы убираем его из BoxConstraints, 
    // чтобы виджет мог растянуться внутри Expanded.
    bool useMinWidth = minWidth > 0;

    return Container(
      // Используем BoxConstraints только для minHeight, если ширина контролируется Expanded
      constraints: useMinWidth ? BoxConstraints(minWidth: minWidth, minHeight: minHeight) : BoxConstraints(minHeight: minHeight),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [startColor, endColor], begin: Alignment.centerLeft, end: Alignment.centerRight),
        borderRadius: BorderRadius.circular(8.0),
        boxShadow: [BoxShadow(color: startColor.withOpacity(0.2), blurRadius: 8, offset: const Offset(0, 4))],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(8.0),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              child: Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600), textAlign: TextAlign.center),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOutlineButton(String text, Color borderColor, VoidCallback onPressed, {bool isFullWidth = false}) {
    final button = OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: borderColor,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        minimumSize: isFullWidth ? const Size(double.infinity, 50) : null,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.0)),
        side: BorderSide(color: borderColor, width: 2),
      ),
      child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
    );
    
    return isFullWidth ? SizedBox(width: double.infinity, height: 50, child: button) : button;
  }

  Widget _buildFeatureCard(BuildContext context, IconData icon, String title, String subtitle, Color iconColor) {
    final bool isMobile = ResponsiveLayout.isMobile(context);
    
    final double titleFontSize = isMobile ? 22 : 20;
    final double subtitleFontSize = isMobile ? 16 : 15;
    final double iconSize = isMobile ? 40 : 24;
    final double iconContainerSize = isMobile ? 64 : 48;
    final CrossAxisAlignment alignment = isMobile ? CrossAxisAlignment.center : CrossAxisAlignment.start;
    final TextAlign textAlign = isMobile ? TextAlign.center : TextAlign.start;

    return Container(
      padding: const EdgeInsets.all(24.0), 
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(color: gray100),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 4, offset: const Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: alignment,
        children: [
          Container(
            width: iconContainerSize, 
            height: iconContainerSize,
            decoration: BoxDecoration(color: iconColor.withOpacity(0.1), borderRadius: BorderRadius.circular(8.0)),
            child: Icon(icon, color: iconColor, size: iconSize),
          ),
          const SizedBox(height: 24),
          Text(
            title, 
            style: TextStyle(fontSize: titleFontSize, fontWeight: FontWeight.bold, color: gray900),
            maxLines: 2, 
            overflow: TextOverflow.ellipsis,
            textAlign: textAlign,
          ),
          const SizedBox(height: 8),
          Text(
            subtitle, 
            style: TextStyle(color: gray600, fontSize: subtitleFontSize),
            maxLines: 4, 
            overflow: TextOverflow.ellipsis,
            textAlign: textAlign,
          ),
        ],
      ),
    );
  }
}