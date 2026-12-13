import 'package:flutter/material.dart';
import 'package:food_runner/screens/payment.dart';
import '/main.dart';
import '/screens/checkout_cart.dart';
import '/screens/settings.dart';
import '/screens/food_description.dart';
import '/screens/checkout_cart.dart';
import '/screens/customer_home.dart';
import '/screens/driver_dashboard.dart';
import '/screens/payment.dart';
import '/screens/settings.dart';

class AppMenuBar extends StatelessWidget {
  final int currentIndex;

  const AppMenuBar({super.key, required this.currentIndex});

  void _goTo(BuildContext context, int index) {
    if (index == currentIndex) return;

    if (index == 0) {
      Navigator.popUntil(context, (route) => route.isFirst);
      return;
    }

    Widget page;
    if (index == 1) {
      page = const PaymentPage();
    } else if (index == 2) {
      page = const CartPage();
    } else {
      page = const SettingsScreen();//Settings
    }
    if (currentIndex == 0) {
          Navigator.push(
            context,
        MaterialPageRoute(builder: (context) => page),
      );
    } else {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => page),
    );
  }
  }

  @override
  Widget build(BuildContext context) {
    return BottomNavigationBar(
      currentIndex: currentIndex,
      onTap: (index) => _goTo(context, index),
      type: BottomNavigationBarType.fixed,
      items: const [
        BottomNavigationBarItem(
          icon: Icon(Icons.home_outlined, size: 30),
          label: 'Home',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.timelapse, size: 30),
          label: 'Orders',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.shopping_bag_outlined, size: 30),
          label: 'Cart',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.settings_outlined, size: 30),
          label: 'Settings',
        ),
      ],
    );
  }
}
