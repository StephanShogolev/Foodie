import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

/// Tabler outline icons (MIT), bundled in `assets/icons`.
enum FoodIcons {
  alert('alert-circle'),
  backAndroid('arrow-left'),
  backIos('chevron-left'),
  bag('shopping-bag'),
  bike('bike'),
  check('check'),
  chef('chef-hat'),
  chefFilled('chef-hat-filled'),
  chevronDown('chevron-down'),
  chevronRight('chevron-right'),
  clock('clock'),
  close('x'),
  creditCard('credit-card'),
  door('door'),
  edit('pencil'),
  eye('eye'),
  eyeOff('eye-off'),
  filter('adjustments-horizontal'),
  heart('heart'),
  heartFilled('heart-filled'),
  home('home'),
  homeFilled('home-filled'),
  kitchen('tools-kitchen-2'),
  locate('current-location'),
  logout('logout'),
  mail('mail'),
  minus('minus'),
  note('note'),
  phone('phone'),
  pin('map-pin'),
  plus('plus'),
  receipt('receipt'),
  receiptFilled('receipt-filled'),
  refresh('refresh'),
  search('search'),
  searchFilled('search-filled'),
  store('building-store'),
  trash('trash'),
  user('user'),
  userFilled('user-filled');

  const FoodIcons(this.file);
  final String file;
}

class FoodIcon extends StatelessWidget {
  const FoodIcon(this.icon, {this.size = 22, this.color, super.key});
  final FoodIcons icon;
  final double size;

  /// Defaults to the surrounding [IconTheme], so buttons tint their own icon.
  final Color? color;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/icons/${icon.file}.svg',
    package: 'foodie_ui',
    width: size,
    height: size,
    excludeFromSemantics: true,
    colorFilter: ColorFilter.mode(
      color ?? IconTheme.of(context).color ?? const Color(0xff203e1b),
      BlendMode.srcIn,
    ),
  );
}
