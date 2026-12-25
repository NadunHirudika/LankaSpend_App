import 'package:flutter/material.dart';

IconData iconForKey(String key) {
  return switch (key) {
    'restaurant' => Icons.restaurant_rounded,
    'shopping_basket' => Icons.shopping_basket_rounded,
    'directions_car' => Icons.directions_car_rounded,
    'bolt' => Icons.bolt_rounded,
    'phone_android' => Icons.smartphone_rounded,
    'shopping_bag' => Icons.shopping_bag_rounded,
    'movie' => Icons.movie_rounded,
    'local_hospital' => Icons.local_hospital_rounded,
    'local_gas_station' => Icons.local_gas_station_rounded,
    'school' => Icons.school_rounded,
    'atm' => Icons.local_atm_rounded,
    'payments' => Icons.payments_rounded,
    'laptop_mac' => Icons.laptop_mac_rounded,
    'replay' => Icons.replay_rounded,
    'trending_up' => Icons.trending_up_rounded,
    'account_balance' => Icons.account_balance_rounded,
    'account_balance_wallet' => Icons.account_balance_wallet_rounded,
    'credit_card' => Icons.credit_card_rounded,
    'flight' => Icons.flight_takeoff_rounded,
    'shield' => Icons.shield_rounded,
    'two_wheeler' => Icons.two_wheeler_rounded,
    'home' => Icons.home_rounded,
    'savings' => Icons.savings_rounded,
    _ => Icons.category_rounded,
  };
}

class CategoryIconBadge extends StatelessWidget {
  final String iconKey;
  final int colorValue;
  final double size;
  final double iconSize;

  const CategoryIconBadge({
    super.key,
    required this.iconKey,
    required this.colorValue,
    this.size = 44,
    this.iconSize = 22,
  });

  @override
  Widget build(BuildContext context) {
    final color = Color(colorValue);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(size * 0.32),
        border: Border.all(
          color: color.withValues(alpha: 0.28),
          width: 1,
        ),
      ),
      child: Icon(
        iconForKey(iconKey),
        color: color,
        size: iconSize,
      ),
    );
  }
}
